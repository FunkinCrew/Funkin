package funkin.graphics;

import flixel.addons.display.FlxRuntimeShader;
import funkin.assets.Assets;
import funkin.graphics.shaders.RuntimePostEffectShader;
import funkin.util.macro.ClassMacro;
import haxe.ds.Map;
import haxe.io.Path;
import lime.graphics.BGFXRenderContext;
import lime.graphics.bgfx.BGFX;
import lime.system.System;
import lime.system.ThreadPool;
import lime.system.WorkOutput;
import lime.utils.Log;
import openfl.Lib;
import openfl.display.Shader;
import openfl.display3D._internal.ShaderCache;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * An async shader pre-compiler
 */
class ShaderPrecompiler
{
  /**
   * The name of the folder that should hold the shader cache.
  **/
  public static final SHADER_CACHE_FOLDER:String = 'shader-cache';

  /**
   * The name of the folder that should hold the bgfx cache.
  **/
  public static final BGFX_CACHE_FOLDER:String = 'bgfx-cache';

  /**
   * The amount of threads the pool has for compilation
   */
  public static var threadCount:Int = #if mobile 2 #elseif desktop 4 #else 1 #end;

  /**
   * The thread pool being used for compilation
   */
  static var pool:Null<ThreadPool> = null;

  /**
   * Whether we are busy compiling shaders right now.
   */
  public static var busy(get, never):Bool;

  static function get_busy():Bool
  {
    return pool != null;
  }

  #if sys
  @:noCompletion
  static var __shaderCacheDirectory:Null<String> = null;
  @:noCompletion
  static var __bgfxCacheDirectory:Null<String> = null;

  /**
   * Initializes the shader cache output folder.
  **/
  public static function initShaderCache():Void
  {
    ShaderCache.getCachePath = function(key:String, extension:String = "bin"):Null<String>
    {
      #if sys
      final shaderFolder = resolveShaderCacheFolder();
      if (shaderFolder != null) return Path.join([shaderFolder, '$key.$extension']);
      else
        return null;
      #else
      return null;
      #end
    };
  }

  /**
   * Initializes BGFX's internal cache output.
  **/
  public static function initBGFXCache():Void
  {
    final bgfxCache = resolveBGFXCacheFolder();

    if (bgfxCache != null) System.setHint('LIME_BGFX_CACHE_PATH', bgfxCache);
  }

  /**
   * Get the folder where the shader cache should be stored at.
   * @return A string of the path. Could be Null!
  **/
  public static function resolveShaderCacheFolder():Null<String>
  {
    if (__shaderCacheDirectory == null)
    {
      try
      {
        final root = System.applicationStorageDirectory;

        if (root != null)
        {
          final cacheRoot = Path.join([root, SHADER_CACHE_FOLDER]);
          final directory = Path.join([
            cacheRoot,
            BGFX.getRendererName(BGFX.getRendererType()).toLowerCase(),
            'v${ShaderCache.CACHE_VERSION}'
          ]);
          FileSystem.createDirectory(directory);
          __shaderCacheDirectory = directory;
        }
      }
      catch (e:Dynamic)
      {
        Log.warn('Could not create shader cache directory: $e');
        __shaderCacheDirectory = null;
      }
    }

    return __shaderCacheDirectory;
  }

  /**
   * Get the folder where the bgfx cache should be stored at.
   * @return A string of the path. Could be Null!
  **/
  public static function resolveBGFXCacheFolder():Null<String>
  {
    if (__bgfxCacheDirectory != null) return __bgfxCacheDirectory;

    try
    {
      final rendererType = BGFX.getRendererType();
      if (rendererType == OPENGL || rendererType == OPENGLES) return null;

      final rendererName = BGFX.getRendererName(rendererType).toLowerCase();
      final path = Path.join([
        System.applicationStorageDirectory,
        BGFX_CACHE_FOLDER,
        rendererName
      ]);

      FileSystem.createDirectory(path);
      __bgfxCacheDirectory = path;
    }
    catch (e:Dynamic)
    {
      Log.warn('Could not create bgfx cache directory: $e');
      __bgfxCacheDirectory = null;
    }

    return __bgfxCacheDirectory;
  }
  #end

  /**
   * Find all shaders to pre-compile and cache them on disk
   */
  public static function compileAll(?onStart:Int->Int->Void, ?onProgress:Int->Int->Void, ?onComplete:Void->Void):Void
  {
    if (!Lib.current.stage.context3D.isBGFX || !ShaderCache.enabled || busy)
    {
      if (onComplete != null) onComplete();
      return;
    }

    // List all the shaders to compile
    final shadersList:Map<String,
      {fragment:String, vertex:String}> = [];

    final trackedErrors:Map<String, String> = [];

    // shader files
    for (asset in Assets.list(SHADER))
    {
      final shaderName = asset.withExt('').toString();
      if (!shadersList.exists(shaderName)) shadersList.set(shaderName, {
        fragment: '',
        vertex: ''
      });

      switch (asset.ext)
      {
        case 'frag':
          shadersList.get(shaderName).fragment = Assets.getText(asset);
        case 'vert':
          shadersList.get(shaderName).vertex = Assets.getText(asset);
      }
    }

    // must run a seperate loop because te vertex & fragment are a different iteration on the loop above
    for (shader in[for (key in shadersList.keys()) key])
    {
      try
      {
        final shaderSources = shadersList.get(shader);
        final isPostEffect = shaderSources.fragment.contains('RUNTIME_POST_EFFECT_SHADER');
        var shaderInstance:FlxRuntimeShader = isPostEffect ? new RuntimePostEffectShader(
          shaderSources.fragment
        ) : new FlxRuntimeShader(shaderSources.fragment, shaderSources.vertex);

        // Update with the processed sources
        @:privateAccess
        {
          shaderInstance.__context = Lib.current.stage.context3D;
          shaderInstance.__processOnly = true;
          shaderInstance.__initGL();
          shaderSources.fragment = shaderInstance.__processedFragmentSource;
          shaderSources.vertex = shaderInstance.__processedVertexSource;
        }
      }
      catch (e:haxe.Exception)
      {
        shadersList.remove(shader);
        trackedErrors.set(shader, e.details());
      }
    }

    // shader classes
    final runtimeShaders = ClassMacro.listSubclassesOf(FlxRuntimeShader);
    for (shaderClass in ClassMacro.listSubclassesOf(Shader))
    {
      // These are not meant to be compiled!
      if (shaderClass == (cast Shader) || runtimeShaders.contains(cast shaderClass)) continue;

      final shaderName:String = Type.getClassName(shaderClass);
      try
      {
        var shaderInstance = Type.createInstance(shaderClass, []);

        @:privateAccess
        {
          shaderInstance.__context = Lib.current.stage.context3D;
          shaderInstance.__processOnly = true;
          shaderInstance.__initGL();
          shadersList.set(shaderName, {
            fragment: shaderInstance.__processedFragmentSource,
            vertex: shaderInstance.__processedVertexSource
          });
        }
      }
      catch (e:haxe.Exception)
      {
        trackedErrors.set(shaderName, e.details());
      }
    }

    final total:Int = Lambda.count(shadersList);

    // filter out what exists in the cache
    var bgfx = Lib.current.stage.context3D.bgfx;
    final missingShadersList:Map<String,
      {fragment:String, vertex:String}> = [
      for (k => v in shadersList) if (
        !ShaderCache.exists(ShaderCache.getKey(bgfx, v.vertex, v.fragment, true))
        || !ShaderCache.exists(ShaderCache.getKey(bgfx, v.vertex, v.fragment, false))
      ) k => v
    ];

    shadersList.clear();

    final jobs:Array<ShaderCompileJob> = [for (name => sources in missingShadersList) {
      name: name,
      vertex: sources.vertex,
      fragment: sources.fragment
    }];
    final jobCount:Int = jobs.length;

    if (onStart != null) onStart(jobCount, total);

    if (jobCount == 0)
    {
      showShaderErrors(trackedErrors);
      if (onComplete != null) onComplete();
      return;
    }

    #if target.threaded
    // a deque is faster & safer than a per-thread array split
    final queue:sys.thread.Deque<ShaderCompileJob> = new sys.thread.Deque();
    for (job in jobs) queue.add(job);

    final threads:Int = Std.int(Math.max(1, Math.min(threadCount, jobCount)));
    var done:Int = 0;
    var finishedThreads:Int = 0;

    final finishThread = () ->
    {
      finishedThreads++;
      if (finishedThreads < threads) return;

      pool = null;
      showShaderErrors(trackedErrors);
      if (onComplete != null) onComplete();
    };

    pool = new ThreadPool(0, threads);
    pool.onProgress.add((result:ShaderCompileResult) ->
    {
      done++;

      if (result.error != null) trackedErrors.set(result.name, result.error);

      if (onProgress != null) onProgress(done, jobCount);
    });
    pool.onComplete.add((_) -> finishThread());
    pool.onUncaughtError.add((e:haxe.Exception) ->
    {
      trackedErrors.set('Shader compilation thread', e.details());
      finishThread();
    });

    for (_ in 0...threads)
    {
      pool.run(compileShaderJob, ({
        queue: queue,
        bgfx: bgfx
      } : ShaderCompileState));
    }
    #else
    showShaderErrors(trackedErrors);
    if (onComplete != null) onComplete();
    #end
  }

  static function showShaderErrors(errors:Map<String, String>):Void
  {
    for (shader => error in errors)
    {
      trace(' SHADERS '.bold().bg_note_left() + ' Failed to compile shader ${shader}:\n${error}');

      funkin.util.WindowUtil.showError('Shader Compilation Error', '${shader}:\n${error}');
    }
  }

  static function compileShaderJob(state:ShaderCompileState, output:WorkOutput):Void
  {
    #if target.threaded
    final job:Null<ShaderCompileJob> = state.queue.pop(false);

    if (job == null)
    {
      output.sendComplete();
      return;
    }

    var error:Null<String> = null;

    try
    {
      error = ShaderCache.precompile(state.bgfx, job.vertex, job.fragment);
    }
    catch (e:haxe.Exception)
    {
      error = e.details();
    }

    output.sendProgress(({
      name: job.name,
      error: error
    } : ShaderCompileResult));
    #else
    output.sendComplete();
    #end
  }
}

/**
 * A entry of a shader to compile
 */
typedef ShaderCompileJob =
{
  var name:String;
  var vertex:String;
  var fragment:String;
}

/**
 * state of a shader being compiled
 */
typedef ShaderCompileState =
{
  #if target.threaded
  var queue:sys.thread.Deque<ShaderCompileJob>;
  #end
  var bgfx:BGFXRenderContext;
}

/**
 * compilation results
 */
typedef ShaderCompileResult =
{
  var name:String;
  var error:Null<String>;
}
