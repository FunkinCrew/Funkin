package funkin.ui;

import funkin.util.FlxStateUtil;
import flixel.FlxSubState;
import flixel.text.FlxText;
import funkin.ui.mainmenu.MainMenuState;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.modding.events.ScriptEvent;
import funkin.modding.IScriptedClass.IEventHandler;
import funkin.modding.module.ModuleHandler;
import funkin.modding.PolymodHandler;
import funkin.util.SortUtil;
import flixel.addons.transition.FlxTransitionableState;
import flixel.addons.transition.FlxTransitionableSubState;
import funkin.util.WindowUtil;
import flixel.util.FlxSort;
import flixel.util.typeLimit.NextState;
import funkin.input.Controls;
import funkin.ui.transition.Transition.FlxTransition;
import funkin.ui.transition.preload.hotreload.HotReloadState.HotReloadStateParams;
import funkin.graphics.FunkinCamera;
#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinHitbox;
import funkin.touch.ui.FunkinBackButton;
import funkin.touch.ui.FunkinOptionsButton;
import funkin.touch.input.PreciseInputHandler;
import funkin.play.notes.NoteDirection;
#end

/**
 * MusicBeatSubState reincorporates the functionality of MusicBeatState into an FlxSubState.
 */
@:nullSafety
class MusicBeatSubState extends FlxTransitionableSubState implements IEventHandler
{
  public var leftWatermarkText:Null<FlxText> = null;
  public var rightWatermarkText:Null<FlxText> = null;
  public var conductorInUse(get, set):Conductor;

  var _conductorInUse:Null<Conductor>;

  function get_conductorInUse():Conductor
  {
    if (_conductorInUse == null) return Conductor.instance;
    return _conductorInUse;
  }

  function set_conductorInUse(value:Conductor):Conductor
  {
    return _conductorInUse = value;
  }

  var controls(get, never):Controls;

  inline function get_controls():Controls return PlayerSettings.player1.controls;

  #if FEATURE_TOUCH_CONTROLS
  public var hitbox:Null<FunkinHitbox>;
  public var backButton:Null<FunkinBackButton>;
  public var optionsButton:Null<FunkinOptionsButton>;
  public var camControls:Null<FunkinCamera>;

  public function addHitbox(visible:Bool = true,
    initInput:Bool = true,
    ?schemeOverride:String,
    ?directionsOverride:Array<NoteDirection>,
    ?colorsOverride:Array<FlxColor>):Void
  {
    if (hitbox != null)
    {
      hitbox.kill();
      remove(hitbox);
      hitbox.destroy();
    }

    if (camControls == null)
    {
      camControls = new FunkinCamera('camControls');
      FlxG.cameras.add(camControls, false);
      camControls.bgColor = 0x0;
    }

    hitbox = new FunkinHitbox(schemeOverride, directionsOverride, colorsOverride);
    hitbox.cameras = [camControls];
    hitbox.visible = visible;
    add(hitbox);

    if (initInput) PreciseInputHandler.initializeHitbox(hitbox);
  }

  public function addBackButton(?xPos:Float = 0,
    ?yPos:Float = 0,
    ?color:FlxColor = FlxColor.WHITE,
    ?confirmCallback:Void->Void = null,
    ?restOpacity:Float = 0.3,
    ?instant:Bool = false):Void
  {
    if (backButton != null) remove(backButton);

    if (camControls == null)
    {
      camControls = new FunkinCamera('camControls');
      FlxG.cameras.add(camControls, false);
      camControls.bgColor = 0x0;
    }

    backButton = new FunkinBackButton(xPos, yPos, color, confirmCallback, restOpacity, instant);
    backButton.cameras = [camControls];
    add(backButton);
  }
  #end

  public function new(bgColor:FlxColor = FlxColor.TRANSPARENT)
  {
    super();
    this.bgColor = bgColor;

    initCallbacks();
  }

  function initCallbacks()
  {
    subStateOpened.add(onOpenSubStateComplete);
    subStateClosed.add(onCloseSubStateComplete);
  }

  override function create():Void
  {
    super.create();

    createWatermarkText();

    Conductor.beatHit.add(this.beatHit);
    Conductor.stepHit.add(this.stepHit);

    initConsoleHelpers();
  }

  override public function destroy():Void
  {
    super.destroy();

    #if FEATURE_TOUCH_CONTROLS
    if (camControls != null) FlxG.cameras.remove(camControls);
    #end

    Conductor.beatHit.remove(this.beatHit);
    Conductor.stepHit.remove(this.stepHit);
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    // Display Conductor info in the watch window.
    FlxG.watch.addQuick('musicTime', FlxG.sound.music?.time ?? 0.0);
    Conductor.watchQuick(conductorInUse);

    var event:UpdateScriptEvent = UpdateScriptEvent.get(elapsed);
    dispatchEvent(event);
  }

  /**
   * Starts the in-transition. Can be called manually at any time.
   */
  override public function transitionIn():Void
  {
    if (hasTransIn)
    {
      if (FlxTransitionableState.skipNextTransIn)
      {
        if (finishTransIn != null)
        {
          finishTransIn();
        }
        return;
      }

      var trans:FlxTransition = createTransition(transIn);

      trans.setStatus(FULL);
      FlxStateUtil.openSubStateAtTop(trans);

      trans.finishCallback = finishTransIn;
      trans.start(OUT);
    }
  }

  /**
   * Starts the out-transition. Can be called manually at any time.
   */
  override public function transitionOut(?onExit:Void->Void):Void
  {
    @:nullSafety(Off)
    _onExit = onExit;
    if (hasTransOut)
    {
      var trans:FlxTransition = createTransition(transOut);

      trans.setStatus(EMPTY);
      FlxStateUtil.openSubStateAtTop(trans);

      trans.finishCallback = finishTransOut;
      trans.start(IN);
    }
    else
    {
      _onExit();
    }
  }

  override function finishTransIn():Void
  {
    FlxStateUtil.closeTransitionAtTop(this);
  }

  override function finishTransOut():Void
  {
    transOutFinished = true;

    if (!_exiting)
    {
      FlxStateUtil.closeTransitionAtTop(this);
    }

    if (_onExit != null)
    {
      _onExit();
    }
  }

  override function onFocus():Void
  {
    super.onFocus();

    var event:ScriptEvent = FocusScriptEvent.get(FOCUS_GAINED);
    dispatchEvent(event);
  }

  override function onFocusLost():Void
  {
    super.onFocusLost();

    var event:ScriptEvent = FocusScriptEvent.get(FOCUS_LOST);
    dispatchEvent(event);
  }

  public function initConsoleHelpers():Void
  {
  }

  /**
   * The parameters to use when hot reloading.
   * Can be overwritten by states to ensure that they're hot reloaded properly.
   * @return HotReloadStateParams
   */
  public function getHotReloadParams():HotReloadStateParams
  {
    return {
      targetState: getConstructor()
    };
  }

  function getConstructor():NextState
  {
    var scriptedNextState:NextState = () ->
    {
      var path:String = _asc?.fullyQualifiedName ?? '';
      var constructorArgs:Array<Dynamic> = _asc?.getConstructorArgs() ?? [];

      var newState:Null<MusicBeatSubState> = MusicBeatSubState.scriptInit(path, ...constructorArgs);
      if (newState == null) return new funkin.ui.mainmenu.MainMenuState();
      return newState;
    }
    var nextState:NextState = _asc != null ? scriptedNextState : _constructor;

    return nextState;
  }

  /**
   * Called right before hot reloading begins.
   */
  public function onPreHotReload():Void
  {
  }

  /**
   * Called right after hot reloading and the state is initalized.
   */
  public function onPostHotReload():Void
  {
  }

  /**
   * Called when a step is hit in the current song.
   * Continues outside of PlayState, for things like animations in menus.
   * @return Whether the event should continue (not canceled).
   */
  public function stepHit():Bool
  {
    if (this.subState != null && !persistentUpdate) return false;

    var event:ScriptEvent = SongTimeScriptEvent.get(SONG_STEP_HIT, conductorInUse.currentBeat, conductorInUse.currentStep);

    dispatchEvent(event, false);

    if (event.eventCanceled)
    {
      event.finish();
      return false;
    }

    event.finish();
    return true;
  }

  /**
   * Called when a beat is hit in the current song.
   * Continues outside of PlayState, for things like animations in menus.
   * @return Whether the event should continue (not canceled).
   */
  public function beatHit():Bool
  {
    if (this.subState != null && !persistentUpdate) return false;

    var event:ScriptEvent = SongTimeScriptEvent.get(SONG_BEAT_HIT, conductorInUse.currentBeat, conductorInUse.currentStep);

    dispatchEvent(event, false);

    if (event.eventCanceled)
    {
      event.finish();
      return false;
    }

    event.finish();
    return true;
  }

  public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    ModuleHandler.callEvent(event);

    if (finish) event.finish();
  }

  function createWatermarkText():Void
  {
    // Both have an xPos of 0, but a width equal to the full screen.
    // The rightWatermarkText is right aligned, which puts the text in the correct spot.
    leftWatermarkText = new FlxText(0, FlxG.height - 18, FlxG.width, '', 12);
    rightWatermarkText = new FlxText(0, FlxG.height - 18, FlxG.width, '', 12);

    // 100,000 should be good enough.
    leftWatermarkText.zIndex = 100000;
    rightWatermarkText.zIndex = 100000;
    leftWatermarkText.scrollFactor.set(0, 0);
    rightWatermarkText.scrollFactor.set(0, 0);
    leftWatermarkText.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    rightWatermarkText.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 16, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);

    add(leftWatermarkText);
    add(rightWatermarkText);
  }

  /**
   * Close this substate and replace it with a different one.
   */
  public function switchSubState(substate:FlxSubState):Void
  {
    this.close();
    this._parentState.openSubState(substate);
  }

  @:nullSafety(Off)
  override function startOutro(onComplete:() -> Void):Void
  {
    var event = StateChangeScriptEvent.get(STATE_CHANGE_BEGIN, null, true);

    dispatchEvent(event, false);

    if (event.eventCanceled)
    {
      event.finish();
      return;
    }

    onComplete();
    event.finish();
  }

  public function replaceSubStateForTransition(targetSubState:FlxSubState):Void
  {
    var event = SubStateScriptEvent.get(SUBSTATE_OPEN_BEGIN, targetSubState, true);

    dispatchEvent(event, false);

    if (event.eventCanceled)
    {
      event.finish();
      return;
    }

    if (FlxStateUtil.cancelTransitionAtTop(this))
    {
      FlxTransitionableState.skipNextTransIn = false;
      FlxTransitionableState.skipNextTransOut = false;
    }

    super.openSubState(targetSubState);
    event.finish();
  }

  override public function openSubState(targetSubState:FlxSubState):Void
  {
    var event = SubStateScriptEvent.get(SUBSTATE_OPEN_BEGIN, targetSubState, true);

    dispatchEvent(event, false);

    if (event.eventCanceled)
    {
      @:privateAccess
      {
        if (_requestSubStateReset && _requestedSubState == null)
        {
          _requestSubStateReset = false;
        }
      }

      event.finish();
      return;
    }

    /*if (FlxStateUtil.cancelTransitionAtTop(this))
      {
        FlxTransitionableState.skipNextTransIn = false;
        FlxTransitionableState.skipNextTransOut = false;
    }*/

    super.openSubState(targetSubState);
    event.finish();
  }

  function onOpenSubStateComplete(targetState:FlxSubState):Void
  {
    var event:SubStateScriptEvent = SubStateScriptEvent.get(SUBSTATE_OPEN_END, targetState, true);
    dispatchEvent(event);
  }

  override public function closeSubState():Void
  {
    var event = SubStateScriptEvent.get(SUBSTATE_CLOSE_BEGIN, this.subState, true);

    dispatchEvent(event, false);

    if (event.eventCanceled)
    {
      event.finish();
      return;
    }

    super.closeSubState();
    event.finish();
  }

  function onCloseSubStateComplete(targetState:FlxSubState):Void
  {
    var event:SubStateScriptEvent = SubStateScriptEvent.get(SUBSTATE_CLOSE_END, targetState, true);
    dispatchEvent(event);
  }
}
