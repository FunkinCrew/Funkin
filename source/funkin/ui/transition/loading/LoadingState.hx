package funkin.ui.transition.loading;

import flixel.FlxState;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxColor;
import funkin.assets.FunkinAssetCache;
import funkin.ui.transition.Transition.TransitionTarget;
import funkin.ui.transition.Transition.TransitionParams;
import lime.app.Promises;
//
// ~PATHS~
//
import funkin.assets.Assets as Assets;
import funkin.assets.Assets.AssetType;
import funkin.assets.FunkinAssetCache;
import funkin.assets.Paths.AssetPath;
import funkin.assets.Paths.MusicAssetPathBuilder;
import funkin.assets.ValidatedPaths as Paths;
import funkin.ui.transition.Transition.TransitionParams;
import funkin.ui.transition.Transition.TransitionTarget;
import funkin.util.FlxStateUtil;
import funkin.util.MainThreadQueue;
import funkin.util.MemoryUtil;
import lime.app.Future;
import lime.app.Promise;
import openfl.media.Sound;

/**
 * Handles the main logic of loading requested assets asynchronously.
 * Only displays a black screen though. Add different appearances in child classes to keep code clean!
 */
@:nullSafety
@:allow(funkin.ui.transition.Transition)
class LoadingState extends MusicBeatSubState
{
  static final LIME:FlxColor = FlxColor.fromString('#32CD32') ?? FlxColor.GREEN; // Because apparently fromString is nullable -_-
  static final BLACK:FlxColor = FlxColor.BLACK;
  static inline final QUERY_PROGRESS_WEIGHT:Float = 0.1;

  var target:TransitionTarget;
  var params:TransitionParams;
  var loadingStagesDone:Int = 0;
  var loadingStageCount:Int = 5;
  var loadingStageProgress:Float = 0.0;

  public var currentProgress(default, null):Float = 0.0; // [0.0, 1.0]

  var completionStarted:Bool = false;
  var transitionCancelled:Bool = false;
  var transitionParent:Null<FlxState> = null;
  var previousPersistentUpdate:Bool = true;
  var previousPersistentDraw:Bool = true;
  var cancelParentUpdate:Bool = true;
  var pendingPostStatePurge:Null<Void->Void> = null;

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    switch (type)
    {
      default:
        return [];
    }
  }

  public function new(?color:FlxColor, target:TransitionTarget, params:TransitionParams)
  {
    // #if FEATURE_DEBUG_FUNCTIONS
    // super(color ?? LIME);
    // #else
    super(color ?? BLACK);
    // #end

    this.target = target;
    this.params = params;
  }

  override public function create():Void
  {
    @:privateAccess
    {
      transitionParent = _parentState;
    }
    if (transitionParent != null)
    {
      previousPersistentUpdate = transitionParent.persistentUpdate;
      previousPersistentDraw = transitionParent.persistentDraw;
    }
    else
    {
      previousPersistentUpdate = FlxG.state.persistentUpdate;
      previousPersistentDraw = FlxG.state.persistentDraw;
    }

    super.create();

    startAssetLoading();

    // Prevent UI elements from the state below from being updated/drawn.
    if (cancelParentUpdate && transitionParent != null)
    {
      transitionParent.persistentUpdate = false;
      if (this.bgColor == FlxColor.TRANSPARENT)
      {
        transitionParent.persistentDraw = true;
      }
      else
      {
        transitionParent.persistentDraw = false;
      }

      // Kill any camera flash from the previous state.
      FlxG.camera.stopFlash();
    }
  }

  override public function transitionIn():Void
  {
    super.transitionIn();

    if (hasTransIn)
    {
      persistentUpdate = true;
    }
  }

  function isSubState():Bool
  {
    switch (target)
    {
      case TransitionTarget.SubState(_, _):
        return true;
      default:
        return false;
    }
  }

  /**
   * Cancel this loading transition. Any asynchronous completion callback is ignored afterwards, and the state below is restored to its previous update and draw behavior.
   */
  public function cancelTransition():Void
  {
    if (transitionCancelled) return;

    transitionCancelled = true;

    if (pendingPostStatePurge != null)
    {
      FlxG.signals.postStateSwitch.remove(pendingPostStatePurge);
      pendingPostStatePurge = null;
    }

    FunkinAssetCache.instance.cancelPurgeCycle();

    restoreParentState();
    transitionParent = null;
    @:nullSafety(Off)
    {
      target = null;
      params = null;
    }

    close();
    #if cpp
    MainThreadQueue.defer(() -> MemoryUtil.collect(true));
    #end
  }

  override public function destroy():Void
  {
    if (!completionStarted && !transitionCancelled)
    {
      transitionCancelled = true;
      FunkinAssetCache.instance.cancelPurgeCycle();
      restoreParentState();
      #if cpp
      MainThreadQueue.defer(() -> MemoryUtil.collect(true));
      #end
    }

    super.destroy();

    transitionParent = null;
    @:nullSafety(Off)
    {
      target = null;
      params = null;
    }
  }

  function restoreParentState():Void
  {
    var parent:Null<FlxState> = transitionParent;
    if (parent == null) parent = FlxG.state;
    if (parent == null) return;

    parent.persistentUpdate = previousPersistentUpdate;
    parent.persistentDraw = previousPersistentDraw;
  }

  function startAssetLoading():Void
  {
    trace('[LOADING] Starting asset loading...');

    loadingStageCount = 5;
    if (params.onPriorityAssetsLoaded != null) loadingStageCount++;
    if (params.onAssetsLoaded != null) loadingStageCount++;
    if (hasAsyncTarget()) loadingStageCount++;

    if (params?.shouldPurgeCache ?? true)
    {
      FunkinAssetCache.instance.preparePurgeCache();
    }

    loadPriorityAssets();
  }

  /**
   * Query asset types one at a time, yielding to the main thread between types.
   */
  function queryAssetTypes(query:(AssetType) -> Array<AssetPath>,
    types:Array<AssetType>):Future<Array<AssetPath>>
  {
    var promise:Promise<Array<AssetPath>> = new Promise<Array<AssetPath>>();

    if (transitionCancelled)
    {
      promise.complete([]);
      return promise.future;
    }

    MainThreadQueue.defer(() -> queryAssetTypeAtIndex(query, types, 0, [], promise));
    return promise.future;
  }

  function queryAssetTypeAtIndex(query:(AssetType) -> Array<AssetPath>,
    types:Array<AssetType>,
    typeIndex:Int,
    results:Array<AssetPath>,
    promise:Promise<Array<AssetPath>>):Void
  {
    if (transitionCancelled)
    {
      promise.complete(results);
      return;
    }

    if (typeIndex >= types.length)
    {
      promise.complete(results);
      return;
    }

    try
    {
      var queriedAssets:Array<AssetPath> = query(types[typeIndex]);
      if (queriedAssets != null)
      {
        for (assetPath in queriedAssets)
        {
          results.push(assetPath);
        }
      }
    }
    catch (error:Dynamic)
    {
      onError(error);
    }

    var nextTypeIndex:Int = typeIndex + 1;
    promise.progress(nextTypeIndex, types.length);

    if (nextTypeIndex >= types.length)
    {
      promise.complete(results);
    }
    else
    {
      MainThreadQueue.defer(() -> queryAssetTypeAtIndex(query, types, nextTypeIndex, results, promise));
    }
  }

  /**
   * Cache the supplied paths in small sequential groups.
   */
  function cacheAssetsInBatches(assetPaths:Array<AssetPath>,
    batchSize:Int,
    cacheBatch:(Array<AssetPath>) -> Future<Array<Future<Bool>>>):Future<Array<Future<Bool>>>
  {
    var promise:Promise<Array<Future<Bool>>> = new Promise<Array<Future<Bool>>>();

    if (assetPaths.length == 0)
    {
      promise.complete([]);
      return promise.future;
    }

    var safeBatchSize:Int = batchSize > 0 ? batchSize : 1;
    MainThreadQueue.defer(() -> cacheAssetBatchAtIndex(assetPaths, safeBatchSize, 0, [], cacheBatch, promise));
    return promise.future;
  }

  function cacheAssetBatchAtIndex(assetPaths:Array<AssetPath>,
    batchSize:Int,
    startIndex:Int,
    loadedResults:Array<Future<Bool>>,
    cacheBatch:(Array<AssetPath>) -> Future<Array<Future<Bool>>>,
    promise:Promise<Array<Future<Bool>>>):Void
  {
    if (transitionCancelled)
    {
      promise.complete(loadedResults);
      return;
    }

    if (startIndex >= assetPaths.length)
    {
      promise.complete(loadedResults);
      return;
    }

    var endIndex:Int = Std.int(Math.min(startIndex + batchSize, assetPaths.length));
    var batch:Array<AssetPath> = assetPaths.slice(startIndex, endIndex);
    var batchFuture:Future<Array<Future<Bool>>>;

    try
    {
      batchFuture = cacheBatch(batch);
    }
    catch (error:Dynamic)
    {
      onError(error);
      promise.progress(endIndex, assetPaths.length);
      MainThreadQueue.defer(() -> cacheAssetBatchAtIndex(assetPaths, batchSize, endIndex, loadedResults, cacheBatch, promise));
      return;
    }

    batchFuture.onProgress((loaded:Int, total:Int) ->
    {
      if (transitionCancelled || total <= 0) return;

      var batchProgress:Float = (loaded / total).clamp(0.0, 1.0);
      var batchLoaded:Int = Std.int(Math.round(batchProgress * (endIndex - startIndex)));
      promise.progress(startIndex + batchLoaded, assetPaths.length);
    });

    batchFuture.onError((error) ->
    {
      if (transitionCancelled)
      {
        promise.complete(loadedResults);
        return;
      }

      onError(error);
      promise.progress(endIndex, assetPaths.length);
      MainThreadQueue.defer(() -> cacheAssetBatchAtIndex(assetPaths, batchSize, endIndex, loadedResults, cacheBatch, promise));
    });

    batchFuture.onComplete((batchResults:Array<Future<Bool>>) ->
    {
      if (transitionCancelled)
      {
        promise.complete(loadedResults);
        return;
      }

      if (batchResults != null)
      {
        for (batchResult in batchResults)
        {
          loadedResults.push(batchResult);
        }
      }

      promise.progress(endIndex, assetPaths.length);
      MainThreadQueue.defer(() -> cacheAssetBatchAtIndex(assetPaths, batchSize, endIndex, loadedResults, cacheBatch, promise));
    });
  }

  function updateStageProgress(progress:Float):Void
  {
    if (transitionCancelled) return;

    var normalizedProgress:Float = progress.clamp(0.0, 1.0);
    loadingStageProgress = Math.max(loadingStageProgress, normalizedProgress);
    updateOverallProgress();
  }

  function completeLoadingStage():Void
  {
    if (transitionCancelled) return;

    loadingStageProgress = 1.0;
    updateOverallProgress();
    loadingStagesDone++;
    loadingStageProgress = 0.0;
    updateOverallProgress();
  }

  function updateOverallProgress():Void
  {
    var candidate:Float = (loadingStagesDone + loadingStageProgress) / loadingStageCount;
    candidate = candidate.clamp(0.0, 1.0);
    currentProgress = Math.max(currentProgress, candidate);
  }

  function reportQueryProgress(loaded:Int, total:Int):Void
  {
    if (total <= 0) return;
    updateStageProgress((loaded / total) * QUERY_PROGRESS_WEIGHT);
  }

  function reportCacheProgress(loaded:Int, total:Int):Void
  {
    if (total <= 0) return;

    var cacheProgress:Float = (loaded / total).clamp(0.0, 1.0);
    updateStageProgress(QUERY_PROGRESS_WEIGHT + (cacheProgress * (1.0 - QUERY_PROGRESS_WEIGHT)));
  }

  function loadPriorityAssets():Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Loading priority assets...');

    var onFinishedLoading:Void->Void = () ->
    {
      if (transitionCancelled) return;
      if (params.onPriorityAssetsLoaded != null)
      {
        completeLoadingStage();

        var callbackCompleted:Bool = false;
        params.onPriorityAssetsLoaded(this.onProgress, () ->
        {
          if (transitionCancelled || callbackCompleted) return;
          callbackCompleted = true;
          completeLoadingStage();
          loadGraphics();
        });
      }
      else
      {
        completeLoadingStage();
        loadGraphics();
      }
    };

    var priorityQuery = params.priorityAssetQuery;
    if (priorityQuery == null)
    {
      // Nothing to load!
      onFinishedLoading();
      return;
    }

    @:privateAccess
    var assetTypes:Array<AssetType> = Assets.ASSET_TYPES.filterNull().copy();

    var queryFuture:Future<Array<AssetPath>> = queryAssetTypes(priorityQuery, assetTypes);
    queryFuture.onProgress(this.reportQueryProgress);
    queryFuture.onError(this.onError);
    queryFuture.onComplete((assetsToLoad:Array<AssetPath>) ->
    {
      if (transitionCancelled) return;
      if (assetsToLoad.length == 0)
      {
        // Nothing to load!
        onFinishedLoading();
        return;
      }

      // Final Future sounds badass ngl
      var future:Future<Array<Future<Bool>>> = cacheAssetsInBatches(assetsToLoad, 12, (batch) -> Assets.cacheAll(batch));
      future.onProgress(this.reportCacheProgress);
      future.onError(this.onError);
      future.onComplete((loadedAssets:Array<Future<Bool>>) ->
      {
        if (transitionCancelled) return;
        var success:Int = 0;
        var error:Int = 0;
        for (loadedAsset in loadedAssets)
        {
          if (!loadedAsset.isComplete)
          {
            trace('HUH? Asset loading is not complete...');
          }
          else if (loadedAsset.isError)
          {
            trace('[LOADING] Error loading priority asset: ${loadedAsset.error}');
            error++;
          }
          else
          {
            success++;
          }
        }

        trace('[LOADING] Finished loading $success/${success + error} priority assets.');
        onFinishedLoading();
      });
    });
  }

  function loadGraphics():Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Loading graphics...');

    // Get the list of assets needed for this state,
    // plus the assets that should always stay loaded across states.
    var assetQuery = params.assetQuery;
    if (assetQuery == null)
    {
      // Nothing to load!
      completeLoadingStage();
      loadSounds();
      return;
    }

    var queryFuture:Future<Array<AssetPath>> = queryAssetTypes(assetQuery, [IMAGE]);
    queryFuture.onProgress(this.reportQueryProgress);
    queryFuture.onError(this.onError);
    queryFuture.onComplete((graphicsToLoad:Array<AssetPath>) ->
    {
      if (transitionCancelled) return;
      if (graphicsToLoad.length == 0)
      {
        // Nothing to load!
        completeLoadingStage();
        loadSounds();
        return;
      }

      // trace('[LOADING] Created promise to cache ${graphicsToLoad.length} total graphics.')
      var future:Future<Array<Future<Bool>>> = cacheAssetsInBatches(graphicsToLoad, 2, (batch) -> Assets.cacheAllFlxGraphics(batch));
      future.onProgress(this.reportCacheProgress);
      future.onError(this.onError);
      future.onComplete((loadedGraphics:Array<Future<Bool>>) ->
      {
        if (transitionCancelled) return;
        // trace('[LOADING] Finished loading graphics, counting results...')
        var success:Int = 0;
        var error:Int = 0;
        for (loadedGraphic in loadedGraphics)
        {
          if (loadedGraphic.isError)
          {
            trace('[LOADING] Error loading graphic: ${loadedGraphic.error}');
            error++;
          }
          else if (!loadedGraphic.isComplete)
          {
            trace('HUH? Asset loading is not complete...');
          }
          else
          {
            success++;
          }
        }

        trace('[LOADING] Finished loading ${success}/${success + error} graphics.');
        completeLoadingStage();
        loadSounds();
      });
    });
  }

  function loadSounds():Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Loading sounds...');

    var assetQuery = params.assetQuery;
    if (assetQuery == null)
    {
      completeLoadingStage();
      loadText();
      return;
    }

    // Get the list of assets needed for this state,
    // plus the assets that should always stay loaded across states.
    var queryFuture:Future<Array<AssetPath>> = queryAssetTypes(assetQuery, [MUSIC, SOUND]);
    queryFuture.onProgress(this.reportQueryProgress);
    queryFuture.onError(this.onError);
    queryFuture.onComplete((soundsToLoad:Array<AssetPath>) ->
    {
      if (transitionCancelled) return;
      trace('[LOADING] Got list of ${soundsToLoad.length} total sounds.');
      if (soundsToLoad.length == 0)
      {
        // Nothing to load!
        completeLoadingStage();
        loadText();
        return;
      }

      var future:Future<Array<Future<Bool>>> = cacheAssetsInBatches(soundsToLoad, 4, (batch) -> Assets.cacheAllSounds(batch));
      future.onProgress(this.reportCacheProgress);
      future.onError(this.onError);
      future.onComplete((loadedSounds:Array<Future<Bool>>) ->
      {
        if (transitionCancelled) return;
        var success:Int = 0;
        var error:Int = 0;
        for (loadedSound in loadedSounds)
        {
          if (loadedSound.isError)
          {
            trace('[LOADING] Error loading sound: ${loadedSound.error}');
            error++;
          }
          else if (!loadedSound.isComplete)
          {
            trace('HUH? Asset loading is not complete...');
          }
          else
          {
            success++;
          }
        }

        #if FEATURE_STREAMED_AUDIO
        // cached bytes for audio streaming, temp.
        var bytedFuture:Future<Array<Future<Bool>>> = Assets.cacheAllBytes(assetQuery(MUSIC));

        bytedFuture.onComplete((loadedStreams:Array<Future<Bool>>) ->
        {
          for (loadedStream in loadedStreams)
          {
            if (loadedStream.isError)
            {
              trace('[LOADING] Error loading streamed sound: ${loadedStream.error}');
              error++;
            }
            else if (!loadedStream.isComplete)
            {
              trace('HUH? Asset loading is not complete...');
            }
            else
            {
              success++;
            }
          }

          trace('[LOADING] Finished loading ${success}/${success + error} sounds.');
          completeLoadingStage();
          loadText();
        });
        #else
        trace('[LOADING] Finished loading ${success}/${success + error} sounds.');
        completeLoadingStage();
        loadText();
        #end
      });
    });
  }

  function loadText():Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Loading text...');

    var assetQuery = params.assetQuery;
    if (assetQuery == null)
    {
      completeLoadingStage();
      loadBytes();
      return;
    }

    // Get the list of assets needed for this state,
    // plus the assets that should always stay loaded across states.
    var queryFuture:Future<Array<AssetPath>> = queryAssetTypes(assetQuery, [
      TEXT,
      JSON,
      SHADER,
      SCRIPT,
      SCRIPTED_CLASS,
      XML
    ]);
    queryFuture.onProgress(this.reportQueryProgress);
    queryFuture.onError(this.onError);
    queryFuture.onComplete((textToLoad:Array<AssetPath>) ->
    {
      if (transitionCancelled) return;
      if (textToLoad.length == 0)
      {
        // Nothing to load!
        completeLoadingStage();
        loadBytes();
        return;
      }

      var future:Future<Array<Future<Bool>>> = cacheAssetsInBatches(textToLoad, 8, (batch) -> Assets.cacheAllText(batch));
      future.onProgress(this.reportCacheProgress);
      future.onError(this.onError);
      future.onComplete((loadedText:Array<Future<Bool>>) ->
      {
        if (transitionCancelled) return;
        var success:Int = 0;
        var error:Int = 0;
        for (textFuture in loadedText)
        {
          if (textFuture.isError)
          {
            trace('[LOADING] Error loading text: ${textFuture.error}');
            error++;
          }
          else if (!textFuture.isComplete)
          {
            trace('HUH? Asset loading is not complete...');
          }
          else
          {
            success++;
          }
        }

        trace('[LOADING] Finished loading ${success}/${success + error} text.');
        completeLoadingStage();
        loadBytes();
      });
    });
  }

  function loadBytes():Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Loading other files...');

    var assetQuery = params.assetQuery;
    if (assetQuery == null)
    {
      completeLoadingStage();
      finishLoadingAssets();
      return;
    }

    // Get the list of assets needed for this state,
    // plus the assets that should always stay loaded across states.
    var queryFuture:Future<Array<AssetPath>> = queryAssetTypes(assetQuery, [
      VIDEO,
      CHART,
      STAGE,
      FONT,
      UNKNOWN
    ]);

    queryFuture.onProgress(this.reportQueryProgress);
    queryFuture.onError(this.onError);
    queryFuture.onComplete((bytesToLoad:Array<AssetPath>) ->
    {
      if (transitionCancelled) return;
      if (bytesToLoad.length == 0)
      {
        trace('[LOADING] No other files to load.');
        // Nothing to load!
        completeLoadingStage();
        finishLoadingAssets();
        return;
      }

      var future:Future<Array<Future<Bool>>> = cacheAssetsInBatches(bytesToLoad, 4, (batch) -> Assets.cacheAllBytes(batch));
      future.onProgress(this.reportCacheProgress);
      future.onError(this.onError);
      future.onComplete((loadedBytes:Array<Future<Bool>>) ->
      {
        if (transitionCancelled) return;
        var success:Int = 0;
        var error:Int = 0;
        for (bytesFuture in loadedBytes)
        {
          if (bytesFuture.isError)
          {
            trace('[LOADING] Error loading files: ${bytesFuture.error}');
            error++;
          }
          else if (!bytesFuture.isComplete)
          {
            trace('HUH? Asset loading is not complete...');
          }
          else
          {
            success++;
          }
        }

        trace('[LOADING] Finished loading ${success}/${success + error} bytes.');
        completeLoadingStage();
        finishLoadingAssets();
      });
    });
  }

  function finishLoadingAssets():Void
  {
    if (transitionCancelled) return;

    if (params.onAssetsLoaded != null)
    {
      trace('[LOADING] Queuing additional loading...');
      var callbackCompleted:Bool = false;
      params.onAssetsLoaded(this.onProgress, () ->
      {
        if (transitionCancelled || callbackCompleted) return;
        callbackCompleted = true;
        completeLoadingStage();
        onFullyComplete();
      });
    }
    else
    {
      trace('[LOADING] Queuing cleanup...');
      onFullyComplete();
    }
  }

  function hasAsyncTarget():Bool
  {
    return switch (target)
    {
      case State(_, async):
        async;
      case SubState(_, async):
        async;
    };
  }

  function onAsyncTargetPrepared():Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Finished createAsync() for target.');
    completeLoadingStage();
  }

  function onAsyncTargetPrepareError(error:Dynamic):Void
  {
    if (transitionCancelled) return;

    trace('[LOADING] createAsync() failed: ${error}');
    // Restore the previous state instead of leaving LoadingState on top forever.
    cancelTransition();
  }

  function onProgress(loaded:Int, total:Int):Void
  {
    if (transitionCancelled) return;
    if (total <= 0) return;

    updateStageProgress(loaded / total);

    trace('[LOADING] Loaded ${loaded}/${total} [Stage $loadingStagesDone/$loadingStageCount] (${currentProgress * 100}%)');
  }

  function onError(error:Any):Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Error loading assets: ${error}');
  }

  /**
   * Purge only after a real state switch has completed.
   * SubState transitions do not get this treatment cuz the parent state remains alive and is expected to keep using its assets.
   */
  function schedulePostStatePurge():Void
  {
    if (pendingPostStatePurge != null) return;

    final shouldPurgeCache:Bool = params?.shouldPurgeCache ?? true;
    final purgeCallback:Void->Void = () ->
    {
      pendingPostStatePurge = null;

      if (transitionCancelled)
      {
        trace('[LOADING] Skipping deferred cache cleanup because the transition was cancelled.');
        return;
      }

      trace('[LOADING] State switch complete; cleaning up transition memory.');
      if (shouldPurgeCache)
      {
        FunkinAssetCache.instance.purgeCache(true);
      }
      else
      {
        #if cpp
        MemoryUtil.collect(true);
        #end
      }
      trace('[LOADING] Deferred cache cleanup complete.');
    };

    pendingPostStatePurge = purgeCallback;
    FlxG.signals.postStateSwitch.addOnce(purgeCallback);
  }

  function onFullyComplete():Void
  {
    if (transitionCancelled) return;
    if (completionStarted)
    {
      trace('[LOADING] Ignoring duplicate completion callback.');
      return;
    }
    completionStarted = true;

    trace('[LOADING] Loading process complete, preparing state transition.');

    if (params.shouldStopMusic && FlxG.sound.music != null)
    {
      FlxG.sound.music.destroy();
      @:nullSafety(Off) {
        FlxG.sound.music = null;
      }
    }

    switch (target)
    {
      case State(nextState, async):
        schedulePostStatePurge();
        cast(FlxG.game, funkin.FunkinGame).switchStateWithPreparation(nextState, async, async ? onAsyncTargetPrepared : null, onAsyncTargetPrepareError);
        @:nullSafety(Off)
        {
          target = null;
          params = null;
        }

      case SubState(targetSubState, async):
        if (params?.shouldPurgeCache ?? true)
        {
          trace('[LOADING] Skipping global cache purge for SubState transition; parent state remains alive.');
        }
        FlxStateUtil.openSubState(targetSubState, async, async ? onAsyncTargetPrepared : null, onAsyncTargetPrepareError);
        @:nullSafety(Off)
        {
          target = null;
          params = null;
        }

      default:
        throw 'No target state provided to LoadingState!';
    }
  }
}
