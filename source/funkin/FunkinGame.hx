package funkin;

import flixel.FlxGame;
import flixel.FlxState;
import funkin.Preferences;
import funkin.modding.ScriptGuard;
import funkin.util.logging.CrashHandler;
import funkin.modding.PolymodHandler;
import funkin.ui.IAsyncState;
import funkin.util.FlxStateUtil;
import funkin.util.MainThreadQueue;
import funkin.util.tasks.TaskHandler;

class FunkinGame extends FlxGame
{
  public static function init():FunkinGame
  {
    var gameWidth:Int = 1280; // Width of the game in pixels.
    var gameHeight:Int = 720; // Height of the game in pixels.
    var initialState:Class<flixel.FlxState> = funkin.InitState; // The FlxState the game starts with.
    var skipSplash:Bool = true; // Whether to skip the flixel splash screen that appears in release mode.
    var framerate:Int = Preferences.unlockedFramerate ? 0 : Preferences.framerate; // How many frames per second the game should run at.

    return new FunkinGame(gameWidth, gameHeight, initialState, framerate, framerate, skipSplash);
  }

  static final UNKNOWN_LIMIT:Int = 30;

  var unknownErrors:Int = 0;
  var _oldState:Null<FlxState> = null;

  static var asyncSwitching:Bool = false;
  static var switchingState:Bool = false;

  public function new(gameWidth:Int = 0,
    gameHeight:Int = 0,
    ?initialState:flixel.util.typeLimit.NextState.InitialState,
    updateFramerate:Int = 60,
    drawFramerate:Int = 60,
    skipSplash:Bool = false,
    startFullscreen:Bool = false)
  {
    super(gameWidth, gameHeight, initialState, updateFramerate, drawFramerate, skipSplash, startFullscreen);
  }

  override function switchState():Void
  {
    if (switchingState || asyncSwitching) return;
    switchingState = true;
    _oldState = null;

    FlxG.signals.preStateCreate.addOnce((state:FlxState) ->
    {
      if (!FlxStateUtil.isLoadingState(state) && Std.isOfType(state, IAsyncState))
      {
        cast(state, IAsyncState).createAsync();
      }
    });

    super.switchState();

    switchingState = false;
  }

  public function switchStateWithPreparation(nextState:flixel.util.typeLimit.NextState,
    asyncPreparation:Bool,
    ?onPrepared:Void->Void,
    ?onPrepareError:Dynamic->Void):Void
  {
    if (switchingState || asyncSwitching)
    {
      if (onPrepareError != null) onPrepareError('A state switch is already in progress.');
      return;
    }

    var newState:FlxState = nextState.createInstance();
    newState._constructor = nextState.getConstructor();

    var oldState:Null<FlxState> = _state;
    var preparedState:Null<FlxState> = newState;
    switchingState = true;
    asyncSwitching = true;
    _oldState = oldState;

    var switchFinished:Bool = false;
    var outroHandled:Bool = false;

    function resetSwitchFlags():Void
    {
      _oldState = null;
      oldState = null;
      preparedState = null;
      onPrepared = null;
      onPrepareError = null;
      switchingState = false;
      asyncSwitching = false;
    }

    function failPreparation(error:Dynamic):Void
    {
      if (switchFinished) return;
      switchFinished = true;

      var failedState:Null<FlxState> = preparedState;
      var errorCallback:Null<Dynamic->Void> = onPrepareError;
      if (_state == oldState && failedState != null) failedState.destroy();
      resetSwitchFlags();

      if (errorCallback != null) errorCallback(error);
      else
        FlxG.log.error('createAsync failed: ' + error);
    }

    function onNextStateReady():Void
    {
      if (switchFinished) return;
      switchFinished = true;

      var stateToCreate:Null<FlxState> = preparedState;
      if (stateToCreate == null)
      {
        resetSwitchFlags();
        return;
      }

      try
      {
        FlxG.cameras.reset();
        FlxG.inputs.onStateSwitch();
        #if FLX_SOUND_SYSTEM
        FlxG.sound.destroy();
        #end

        FlxG.signals.preStateSwitch.dispatch();

        #if FLX_RECORD
        FlxRandom.updateStateSeed();
        #end

        // Destroy the old state (if there is an old state)
        if (oldState != null) oldState.destroy();
        oldState = null;

        // we need to clear bitmap cache only after previous state is destroyed, which will reset useCount for FlxGraphic objects
        FlxG.bitmap.clearCache();

        _state = stateToCreate;
        stateToCreate.create();

        _nextState = null;

        if (_gameJustStarted) gameStart();

        #if FLX_DEBUG
        debugger.console.registerObject('state', stateToCreate);
        #end

        FlxG.signals.postStateSwitch.dispatch();
      }
      catch (error:Dynamic)
      {
        resetSwitchFlags();
        throw error;
      }

      resetSwitchFlags();
    }

    function finishPreparation():Void
    {
      if (switchFinished) return;

      var preparedCallback:Null<Void->Void> = onPrepared;
      onPrepared = null;
      if (preparedCallback != null) preparedCallback();
      onNextStateReady();
    }

    function onOutroComplete():Void
    {
      if (outroHandled || switchFinished) return;
      outroHandled = true;

      var stateToPrepare:Null<FlxState> = preparedState;
      if (_state != oldState)
      {
        FlxG.log.warn("`onOutroComplete` was called after the state was switched. This will be ignored");
        if (_state != stateToPrepare && stateToPrepare != null) stateToPrepare.destroy();
        switchFinished = true;
        resetSwitchFlags();
        return;
      }

      if (stateToPrepare == null)
      {
        switchFinished = true;
        resetSwitchFlags();
        return;
      }

      var hasAsyncState:Bool = !FlxStateUtil.isLoadingState(stateToPrepare) && Std.isOfType(stateToPrepare, IAsyncState);
      if (!hasAsyncState)
      {
        finishPreparation();
        return;
      }

      if (!asyncPreparation)
      {
        try
        {
          cast(stateToPrepare, IAsyncState).createAsync();
        }
        catch (error:Dynamic)
        {
          failPreparation(error);
          return;
        }

        finishPreparation();
        return;
      }

      var asyncState:Null<FlxState> = stateToPrepare;
      TaskHandler.performSimpleTask(() ->
      {
        if (asyncState != null) cast(asyncState, IAsyncState).createAsync();
        return true;
      }).onComplete((_) -> MainThreadQueue.defer(() ->
        {
          asyncState = null;
          if (!asyncSwitching || switchFinished) return;
          finishPreparation();
        })).onError((error) -> MainThreadQueue.defer(() ->
        {
          asyncState = null;
          if (!asyncSwitching || switchFinished) return;
          failPreparation(error);
        }));
    }

    try
    {
      if (_gameJustStarted) FlxG.signals.preGameStart.dispatch();
      FlxG.signals.preStateCreate.dispatch(newState);

      if (oldState == null) onOutroComplete();
      else
        oldState.startOutro(onOutroComplete);
    }
    catch (error:Dynamic)
    {
      if (!switchFinished)
      {
        switchFinished = true;
        resetSwitchFlags();
      }
      throw error;
    }
  }

  override function update(deltaTime:Float):Void
  {
    if (!guarding())
    {
      super.update(deltaTime);
      return;
    }

    try
    {
      super.update(deltaTime);
      unknownErrors = 0;
    }
    catch (e:Dynamic)
    {
      var stack:Array<haxe.CallStack.StackItem> = captureStack();
      if (!absorb(e, 'an update'))
      {
        CrashHandler.pendingStack = stack;
        throw e;
      }
    }
  }

  override function draw():Void
  {
    if (!guarding())
    {
      super.draw();
      return;
    }

    try
    {
      super.draw();
      unknownErrors = 0;
    }
    catch (e:Dynamic)
    {
      var stack:Array<haxe.CallStack.StackItem> = captureStack();
      if (!absorb(e, 'a draw'))
      {
        CrashHandler.pendingStack = stack;
        throw e;
      }
    }
  }

  function guarding():Bool
  {
    return PolymodHandler.loadedModIds.length > 0;
  }

  function captureStack():Array<haxe.CallStack.StackItem>
  {
    try
    {
      return haxe.CallStack.exceptionStack(true);
    }
    catch (_:Dynamic)
    {
      return [];
    }
  }

  function absorb(error:Dynamic, context:String):Bool
  {
    if (ScriptGuard.handle(error, context))
    {
      unknownErrors = 0;
      return true;
    }

    if (PolymodHandler.loadedModIds.length == 0) return false;

    unknownErrors++;
    if (unknownErrors >= UNKNOWN_LIMIT) return false;

    if (unknownErrors == 1) ScriptGuard.reportUnknown(error, context);

    return true;
  }
}
