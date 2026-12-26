package funkin.ui.debug.charting.components.playbar;

#if FEATURE_CHART_EDITOR
import haxe.ui.containers.Absolute;
import haxe.ui.containers.Box;
import haxe.ui.events.MouseEvent;

/**
 * The plus and minus buttons for the mixer faders in the bottom bar of the chart editor.
 */
class ChartEditorMixerStepButton extends Absolute
{
  static final GLYPH_LENGTH:Int = 6;
  static final GLYPH_THICKNESS:Int = 2;

  /**
   * Called when the button is pressed. Holding it down is handled by the mixer.
   */
  public var onPressed:Null<Void->Void> = null;

  var horizontal:Box;
  var vertical:Null<Box> = null;

  public function new(plus:Bool, w:Int, h:Int)
  {
    super();
    styleNames = 'playbarMixerStep';
    width = w;
    height = h;

    horizontal = glyph(GLYPH_LENGTH, GLYPH_THICKNESS, w, h);
    if (plus) vertical = glyph(GLYPH_THICKNESS, GLYPH_LENGTH, w, h);

    registerEvent(MouseEvent.MOUSE_OVER, _ -> styleNames = 'playbarMixerStepHover');
    registerEvent(MouseEvent.MOUSE_OUT, _ -> styleNames = 'playbarMixerStep');
    registerEvent(MouseEvent.MOUSE_DOWN, _ ->
    {
      if (onPressed != null) onPressed();
    });
  }

  function glyph(glyphWidth:Int, glyphHeight:Int, w:Int, h:Int):Box
  {
    var box:Box = new Box();
    box.styleNames = 'playbarMixerStepGlyph';
    box.width = glyphWidth;
    box.height = glyphHeight;
    box.left = Std.int((w - glyphWidth) / 2);
    box.top = Std.int((h - glyphHeight) / 2);
    addComponent(box);
    return box;
  }
}
#end
