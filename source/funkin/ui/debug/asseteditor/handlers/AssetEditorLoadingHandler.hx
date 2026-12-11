package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.assets.Paths.AnimateAtlasAssetPathBuilder;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import haxe.io.Path;

/**
 * Loads the game's assets for the Asset Editor, showing a throbber meanwhile.
 * Doesn't apply to building stuff (thats main thread only still!)
 */
@:nullSafety
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorLoadingHandler
{
  static final THROBBER_SIZE:Int = 48;
  static final THROBBER_MARGIN:Float = 24;

  /**
   * How long loading takes before the throbber shows, in seconds.
   */
  static final THROBBER_DELAY:Float = 0.15;

  /**
   * The throbber turns in steps.
   */
  static final THROBBER_STEPS_PER_SECOND:Int = 8;

  static final THROBBER_ANGLE_STEPS:Int = 12;

  /**
   * Make the throbber, on a camera of its own drawn over everything.
   */
  public static function setupLoadingThrobber(state:AssetEditorState):Void
  {
    var camera:FunkinCamera = new FunkinCamera('assetEditorLoading');
    camera.bgColor = 0x00000000;
    camera.flashSprite.mouseEnabled = false;
    camera.flashSprite.mouseChildren = false;
    FlxG.cameras.add(camera, false);

    var throbber:FunkinSprite = new FunkinSprite().loadTexture(Paths.image('ui/loading/throbber').toFlxGraphicAsset());
    throbber.setGraphicSize(THROBBER_SIZE, THROBBER_SIZE);
    throbber.updateHitbox();
    throbber.cameras = [camera];
    throbber.scrollFactor.set(0, 0);
    throbber.visible = false;
    state.add(throbber);

    state.loadingCamera = camera;
    state.loadingThrobber = throbber;
  }

  /**
   * Cache assets in the background and parse their texture atlases.
   * @param onLoaded Called once everything's loaded or failed, unless the editor closed.
   */
  public static function loadAssets(state:AssetEditorState, assetPaths:Array<AssetPath>, onLoaded:Void->Void):Void
  {
    state.pendingLoads++;
    var finished:Bool = false;
    var existing:Array<AssetPath> = assetPaths.filter(path -> path != null && path.exists());
    function cached():Void
    {
      if (finished) return;
      finished = true;
      state.pendingLoads--;
      if (state.criticalFailure) return;

      for (atlas in getAtlasPaths(existing)) queueStep(state, () -> parseAtlas(atlas));
      queueStep(state, onLoaded);
    }
    Assets.cacheAll(existing).onComplete(_ -> cached()).onError(_ -> cached());
  }

  /**
   * Do something on a later frame, after the steps queued before it.
   */
  public static function queueStep(state:AssetEditorState, step:Void->Void):Void
  {
    state.pendingLoads++;
    state.loadingSteps.push(step);
  }

  /**
   * The texture atlases among some assets, found by their `Animation.json`.
   */
  static function getAtlasPaths(assetPaths:Array<AssetPath>):Array<AnimateAtlasAssetPathBuilder>
  {
    var results:Array<AnimateAtlasAssetPathBuilder> = [];
    var seen:Map<String, Bool> = [];
    for (assetPath in assetPaths)
    {
      if (Path.withoutDirectory(assetPath.id) != 'Animation.json') continue;
      var atlas:AnimateAtlasAssetPathBuilder = Paths.animateAtlas(Path.directory(assetPath.id), false, assetPath.library);
      var key:String = atlas.toString();
      if (seen.exists(key)) continue;
      seen.set(key, true);
      results.push(atlas);
    }
    return results;
  }

  /**
   * Parse a texture atlas into flixel-animate's cache.
   */
  static function parseAtlas(atlas:AnimateAtlasAssetPathBuilder):Void
  {
    try
    {
      Assets.getAnimateAtlas(atlas, {});
    }
    catch (e:Dynamic)
    {
      trace('AssetEditorLoadingHandler - Could not parse texture atlas $atlas: $e');
    }
  }

  /**
   * Every asset a registry entry uses.
   */
  public static function queryAssets(query:AssetType->Array<AssetPath>):Array<AssetPath>
  {
    var results:Array<AssetPath> = [];
    for (type in [IMAGE, XML, JSON, TEXT, SOUND, SHADER])
    {
      try
      {
        var found:Null<Array<Dynamic>> = query(type);
        if (found == null) continue;
        for (path in found)
        {
          if (Std.isOfType(path, AssetPath)) results.push(path);
        }
      }
      catch (e:Dynamic)
      {
        trace('AssetEditorLoadingHandler - Could not query assets: $e');
      }
    }
    return results;
  }

  /**
   * Show the throbber while something is loading, and turn it.
   */
  public static function updateLoadingThrobber(state:AssetEditorState, elapsed:Float):Void
  {
    var throbber:Null<FunkinSprite> = state.loadingThrobber;
    var camera:Null<FunkinCamera> = state.loadingCamera;
    if (throbber == null || camera == null) return;

    if (state.loadingSteps.length > 0 && throbber.visible)
    {
      var step:Null<Void->Void> = state.loadingSteps.shift();
      if (step != null)
      {
        state.pendingLoads--;
        if (!state.criticalFailure) step();
      }
    }

    if (state.pendingLoads <= 0)
    {
      state.loadingElapsed = 0;
      throbber.visible = false;
      return;
    }

    state.loadingElapsed += elapsed;
    throbber.visible = state.loadingSteps.length > 0 || state.loadingElapsed >= THROBBER_DELAY;
    if (!throbber.visible) return;

    if (camera.width != FlxG.width || camera.height != FlxG.height) camera.setSize(FlxG.width, FlxG.height);
    throbber.setPosition(FlxG.width - THROBBER_MARGIN - throbber.width, FlxG.height - THROBBER_MARGIN - throbber.height);
    var step:Int = Math.floor(state.loadingElapsed * THROBBER_STEPS_PER_SECOND) % THROBBER_ANGLE_STEPS;
    throbber.angle = 360 / THROBBER_ANGLE_STEPS * step;
  }

  /**
   * Remove the throbber's camera.
   */
  public static function disposeLoadingThrobber(state:AssetEditorState):Void
  {
    var camera:Null<FunkinCamera> = state.loadingCamera;
    if (camera != null && FlxG.cameras.list.contains(camera)) FlxG.cameras.remove(camera);
    state.loadingCamera = null;
    state.loadingThrobber = null;
  }
}
#end
