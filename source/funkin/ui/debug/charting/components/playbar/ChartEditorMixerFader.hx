package funkin.ui.debug.charting.components.playbar;

#if FEATURE_CHART_EDITOR
import haxe.ui.containers.Absolute;
import haxe.ui.containers.Box;
import haxe.ui.core.Screen;
import haxe.ui.events.MouseEvent;

/**
 * A fader for the mixer in the bottom bar of the chart editor.
 */
class ChartEditorMixerFader extends Absolute
{
  static final THUMB_WIDTH:Int = 8;
  static final THUMB_HEIGHT:Int = 18;
  static final TRACK_HEIGHT:Int = 4;
  static final CENTER_HEIGHT:Int = 12;
  static final FADER_HEIGHT:Int = 20;

  /**
   * Values this close to the middle snap to it while dragging.
   */
  static final CENTER_SNAP:Float = 0.75;

  public var min:Float;
  public var max:Float;
  public var step:Float;
  public var faderValue(default, set):Float = 0.0;

  /**
   * Called when the user changes the value.
   */
  public var onValueChanged:Null<Float->Void> = null;

  /**
   * Called when the user presses the fader, so its strip can take keyboard focus.
   */
  public var onGrabbed:Null<Void->Void> = null;

  var track:Box;
  var fill:Box;
  var center:Box;
  var thumb:Box;
  var dragging:Bool = false;
  var fillStyle:String = 'mixerFaderFillBoost';

  /**
   * Whether the channel is muted, which greys the fill out.
   */
  public var muted(default, set):Bool = false;

  function set_muted(value:Bool):Bool
  {
    if (value == muted) return value;
    muted = value;
    layoutParts();
    return value;
  }

  public function new(min:Float, max:Float, step:Float)
  {
    super();
    this.min = min;
    this.max = max;
    this.step = step;
    height = FADER_HEIGHT;

    track = part('mixerFaderTrack');
    fill = part('mixerFaderFillBoost');
    center = part('mixerFaderCenter');
    thumb = part('mixerFaderThumb');

    registerEvent(MouseEvent.MOUSE_DOWN, onMouseDown);
    registerEvent(MouseEvent.MOUSE_WHEEL, onMouseWheel);
    registerEvent(MouseEvent.RIGHT_CLICK, _ -> userSet(0.0));
    registerEvent(MouseEvent.DBL_CLICK, _ -> userSet(0.0));
  }

  function part(style:String):Box
  {
    var box:Box = new Box();
    box.styleNames = style;
    addComponent(box);
    return box;
  }

  /**
   * Resize the fader and lay its parts out again.
   */
  public function setFaderWidth(w:Float):Void
  {
    if (width != w) width = w;
    layoutParts();
  }

  function set_faderValue(v:Float):Float
  {
    if (v == faderValue) return v;
    faderValue = v;
    layoutParts();
    return v;
  }

  function valueToX(v:Float):Float
  {
    var usable:Float = (width ?? 0.0) - THUMB_WIDTH;
    return THUMB_WIDTH / 2 + (v - min) / (max - min) * usable;
  }

  function layoutParts():Void
  {
    var w:Float = width ?? 0.0;
    if (w <= 0) return;

    var centerX:Float = valueToX(0.0);
    var valueX:Float = valueToX(faderValue);

    track.left = 0;
    track.top = (FADER_HEIGHT - TRACK_HEIGHT) / 2;
    track.width = w;
    track.height = TRACK_HEIGHT;

    var fillWidth:Float = Math.abs(valueX - centerX);
    fill.hidden = fillWidth < 1;
    fill.left = Math.min(centerX, valueX);
    fill.top = track.top;
    fill.width = Math.max(fillWidth, 1);
    fill.height = TRACK_HEIGHT;
    var trackStyle:String = muted ? 'mixerFaderTrackMuted' : 'mixerFaderTrack';
    if (track.styleNames != trackStyle) track.styleNames = trackStyle;

    var style:String = muted ? 'mixerFaderFillMuted' : (faderValue > 0 ? 'mixerFaderFillBoost' : 'mixerFaderFillCut');
    if (style != fillStyle)
    {
      fillStyle = style;
      fill.styleNames = style;
    }

    center.left = Math.round(centerX) - 1;
    center.top = (FADER_HEIGHT - CENTER_HEIGHT) / 2;
    center.width = 2;
    center.height = CENTER_HEIGHT;

    thumb.left = Math.round(valueX - THUMB_WIDTH / 2);
    thumb.top = (FADER_HEIGHT - THUMB_HEIGHT) / 2;
    thumb.width = THUMB_WIDTH;
    thumb.height = THUMB_HEIGHT;
  }

  function userSet(v:Float):Void
  {
    v = Math.round(v / step) * step;
    v = Math.min(max, Math.max(min, v));
    if (v == faderValue) return;
    faderValue = v;
    if (onValueChanged != null) onValueChanged(v);
  }

  /**
   * Move the fader by a number of steps, like the stepper buttons and arrow keys do.
   */
  public function stepBy(steps:Int):Void
  {
    userSet(faderValue + steps * step);
  }

  function valueAtScreenX(screenX:Float):Float
  {
    var usable:Float = (width ?? 0.0) - THUMB_WIDTH;
    if (usable <= 0) return faderValue;
    var ratio:Float = (screenX - screenLeft - THUMB_WIDTH / 2) / usable;
    var v:Float = min + ratio * (max - min);
    return Math.abs(v) < CENTER_SNAP ? 0.0 : v;
  }

  function onMouseDown(event:MouseEvent):Void
  {
    if (dragging) return;
    dragging = true;
    Screen.instance.registerEvent(MouseEvent.MOUSE_MOVE, onScreenMouseMove);
    Screen.instance.registerEvent(MouseEvent.MOUSE_UP, onScreenMouseUp);
    if (onGrabbed != null) onGrabbed();
    userSet(valueAtScreenX(event.screenX));
  }

  function onScreenMouseMove(event:MouseEvent):Void
  {
    if (dragging) userSet(valueAtScreenX(event.screenX));
  }

  function onScreenMouseUp(_:MouseEvent):Void
  {
    stopDragging();
  }

  function stopDragging():Void
  {
    dragging = false;
    Screen.instance.unregisterEvent(MouseEvent.MOUSE_MOVE, onScreenMouseMove);
    Screen.instance.unregisterEvent(MouseEvent.MOUSE_UP, onScreenMouseUp);
  }

  function onMouseWheel(event:MouseEvent):Void
  {
    userSet(faderValue + (event.delta > 0 ? step : -step));
  }

  override public function destroy():Void
  {
    if (dragging) stopDragging();
    super.destroy();
  }
}
#end
