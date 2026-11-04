package funkin.ui.transition.preload.hotreload;

import flixel.util.typeLimit.NextState;
import funkin.assets.FunkinAssetCache;
import funkin.ui.title.TitleState;
import funkin.ui.transition.progress.FunkinProgressBar;
import funkin.util.tasks.TaskHandler;

/**
 * State which reloads all the game's data and assets.
 * Use when pressing F5 (to force a hot reload) or when the mod list has updated.
 *
 * Includes a progress bar and a throbber to indicate progress and working status.
 */
typedef HotReloadStateParams =
{
  /**
   * Callback for when hotreloading finishes.
   */
  var ?onComplete:Void->Void;

  /**
   * The state to switch to after hot reloading is complete.
   * If `null`, `HotReloadState` will go to the Title instead unless explicitly specified in `onComplete`
   */
  var ?targetState:NextState;

  /**
   * If `true`, only purge and rebuild the asset cache. Mods, scripts and registries are NOT reloaded.
   * For when those were already reloaded by `ModReloader` before getting here, like the mod menu does.
   */
  var ?purgeOnly:Bool;

  var ?scriptOnly:Bool;
}

@:nullSafety
class HotReloadState extends MusicBeatState
{
  static final BAR_PAD:Int = 16;
  static final BAR_HEIGHT:Int = 24;

  /**
   * The progress bar instance.
   */
  var progressBar:FunkinProgressBar;

  var onComplete:Null<Void->Void> = null;
  var targetState:Null<NextState> = null;
  var purgeOnly:Bool = false;
  var scriptOnly:Bool = false;
  // Status.
  var hasStartedLoading:Bool = false;
  var isComplete:Bool = false;
  var transitioning:Bool = false;
  var totalElapsed:Float = 0;

  public function new(?params:HotReloadStateParams)
  {
    super();
    @:nullSafety(Off)
    {
      this.onComplete = params?.onComplete ?? null;
      this.targetState = params?.targetState ?? null;
      this.scriptOnly = params?.scriptOnly ?? false;
    }

    progressBar = new FunkinProgressBar();
  }

  override public function create():Void
  {
    super.create();

    FlxG.plugins.get(funkin.util.plugins.EvacuateDebugPlugin).active = false;
    FlxG.plugins.get(funkin.util.plugins.ReloadAssetsDebugPlugin).active = false;
    #if FEATURE_TOUCH_CONTROLS
    FlxG.plugins.get(funkin.util.plugins.TouchPointerPlugin).active = false;
    #end
  }

  override function createWatermarkText():Void
  {
    // Do nothing.
    // Fixes a specific bug where the game tries to render the 0-character long text,
    // fails and shits its pants.
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (transitioning) return;

    if (!hasStartedLoading)
    {
      hasStartedLoading = true;

      if (scriptOnly)
      {
        progressBar.build();
        progressBar.updateProgress(1, 10);
        add(progressBar);

        queueLoadEnabledMods();
      }
      else
      {
        queuePurgeCache();
      }
    }

    if (isComplete)
    {
      funkin.modding.PolymodErrorHandler.printQueuedErrors();
      funkin.data.DataError.printQueuedErrors();

      moveToTitleState();
    }
  }

  /**
   * Step 1. Forcibly clear all assets in the `FunkinAssetCache`.
   */
  function queuePurgeCache():Void
  {
    beginStep('purge cache');

    TaskHandler.performSimpleTask(() ->
    {
      // Clears PERMANENT assets, you should know.
      FunkinAssetCache.instance.forceClearCache();

      return true;
    }).onComplete((_) -> afterPurgeCache()).onError((error) ->
      {
        reportStepFailed('purge cache', error);
        afterPurgeCache();
      });
  }

  function afterPurgeCache():Void
  {
    trace('queuePurgeCache.onComplete()');

    FunkinAssetCache.instance.clearCoreAssetCache();
    // We dont want to keep old packs in memory anymore, they are destroyed!
    funkin.ui.transition.StickerTransition.clearCachedPacks();
    // OK now that we've purged the asset cache, we can display the progress bar
    // without the assets for it getting purged while they're in use.
    // NOTE: onComplete() is run in the main thread.
    progressBar.build();
    progressBar.setProgress(1 / 10);
    add(progressBar);

    rebuildSoundTray();

    if (purgeOnly)
    {
      queueRebuildAssetLists();
      return;
    }

    // Start the next step.
    queueLoadEnabledMods();
  }

  /**
   * The only step after purging, if `purgeOnly` is set. Rebuilds the asset lists the purge may have cleared,
   * since mods, scripts and registries were already reloaded.
   */
  function queueRebuildAssetLists():Void
  {
    beginStep('rebuild asset lists');

    TaskHandler.performSimpleTask(() ->
    {
      FunkinAssetCache.instance.cacheAssetLists(true);

      return true;
    }).onComplete((_) -> afterRebuildAssetLists()).onError((error) ->
      {
        reportStepFailed('rebuild asset lists', error);
        afterRebuildAssetLists();
      });
  }

  function afterRebuildAssetLists():Void
  {
    progressBar.setProgress(0.2);
    ModReloader.cachePersistentAssets((progress) -> updateReloadProgress(progress, 0.2, 0.8), () ->
    {
      progressBar.setProgress(1);
      isComplete = true;
    });
  }

  /**
   * Step 2. Reload the enabled mods, scripts and registries.
   * We can just use the modreloader for this step
   */
  function queueLoadEnabledMods():Void
  {
    ModReloader.reload((progress) -> updateReloadProgress(progress), () -> isComplete = true, !scriptOnly);
  }

  function updateReloadProgress(progress:Float, start:Float = 0.1, span:Float = 0.9):Void
  {
    var normalizedProgress:Float = Math.max(0.0, Math.min(1.0, progress));
    progressBar.setProgress(start + (normalizedProgress * span));
  }

  function rebuildSoundTray():Void
  {
    // Since its graphics got destroyed,
    // we have to manually reconstruct the sound tray.
    @:privateAccess
    {
      FlxG.game.removeChild(FlxG.game.soundTray);
      FlxG.game.soundTray = Type.createInstance(FlxG.game._customSoundTray, []);
      FlxG.game.addChild(FlxG.game.soundTray);
    }
  }

  function beginStep(step:String):Void
  {
    trace('Queue task: $step...');
  }

  function reportStepFailed(step:String, error:Dynamic):Void
  {
    var message:String = 'Hot reload step "$step" failed: $error';

    FlxG.log.error(message);
  }

  /**
   * Move to the title screen state once we are done with the hot reload.
   */
  function moveToTitleState():Void
  {
    if (transitioning) return;

    trace('Transitioning to title state...');
    transitioning = true;

    FlxG.plugins.get(funkin.util.plugins.EvacuateDebugPlugin).active = true;
    FlxG.plugins.get(funkin.util.plugins.ReloadAssetsDebugPlugin).active = true;
    #if FEATURE_TOUCH_CONTROLS
    FlxG.plugins.get(funkin.util.plugins.TouchPointerPlugin).active = true;
    #end
    FlxG.keys.enabled = true;
    funkin.util.plugins.ReloadAssetsDebugPlugin.hotReloadInProgress = false;
    var postHotReloadCallback = () ->
    {
      var state:Dynamic = cast FlxG.state;
      if (state is MusicBeatState || state is MusicBeatSubState)
      {
        state.onPostHotReload();
      }
    }

    // This'll dispatch after create() is called when the state is created.
    FlxG.signals.postStateSwitch.addOnce(postHotReloadCallback);

    if (targetState != null)
    {
      if (onComplete != null) onComplete();

      funkin.ui.transition.Transition.switchState(targetState, {
        transition: None
      });
    }
    else
    {
      if (onComplete != null)
      {
        // Assume `onComplete` handles switching to the next state.
        this.onComplete();
        return;
      }

      // Fallback to TitleState.
      if (InitState.customTitleState != null)
      {
        funkin.ui.transition.Transition.switchState(InitState.customTitleState, {
          assetQuery: InitState.customTitleStateAssetsQuery,
          transition: None
        });
        return;
      }

      funkin.ui.transition.Transition.switchState(() -> new TitleState(), {
        assetQuery: TitleState.queryAssets,
        transition: None
      });
    }
  }
}
