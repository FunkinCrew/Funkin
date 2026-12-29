package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;

/**
 * Mouse-drag support for the Asset Editor's NoteStyle Strumline preview.
 */
class AssetEditorNoteStyleDragHandler
{
  static var dragging:Bool = false;
  static var dragOffsetX:Float = 0.0;
  static var dragOffsetY:Float = 0.0;
  static var activeLine:Null<FlxSpriteGroup> = null;
  static var lastOffsetX:Float = 0.0;
  static var lastOffsetY:Float = 0.0;

  /**
   * Update the drag state for one frame.
   *
   * @param line The Strumline preview to drag.
   * @param camera Camera used to convert the pointer into world coordinates.
   * @param baseX Un-offset X position of the Strumline.
   * @param baseY Un-offset Y position of the Strumline.
   * @param enabled Only allow dragging when Strumline offsets are selected.
   * @param onDrag Called while dragging with the current relative X/Y offsets.
   * @param onDragEnd Called once after release with the final relative offsets.
   */
  public static function update(line:Null<FlxSpriteGroup>, camera:FlxCamera, baseX:Float, baseY:Float, enabled:Bool, ?onDrag:Float->Float->Void, ?onDragEnd:Float->Float->Void):Void
  {
    if (!enabled || line == null || camera == null)
    {
      if (dragging) finishDrag(onDragEnd);
      return;
    }

    var mouse:FlxPoint = FlxG.mouse.getWorldPosition(camera);

    if (!dragging && FlxG.mouse.justPressed && line.overlapsPoint(mouse))
    {
      dragging = true;
      activeLine = line;
      dragOffsetX = mouse.x - line.x;
      dragOffsetY = mouse.y - line.y;
      lastOffsetX = line.x - baseX;
      lastOffsetY = line.y - baseY;
    }

    if (dragging && activeLine == line)
    {
      if (FlxG.mouse.pressed)
      {
        line.x = mouse.x - dragOffsetX;
        line.y = mouse.y - dragOffsetY;

        lastOffsetX = line.x - baseX;
        lastOffsetY = line.y - baseY;

        if (onDrag != null) onDrag(lastOffsetX, lastOffsetY);
      }

      if (FlxG.mouse.justReleased)
        finishDrag(onDragEnd);
    }

    mouse.put();
  }

  static function finishDrag(onDragEnd:Null<Float->Float->Void>):Void
  {
    if (!dragging) return;

    dragging = false;
    activeLine = null;

    if (onDragEnd != null)
      onDragEnd(lastOffsetX, lastOffsetY);
  }

  /** Cancel a drag, for example when the selected object changes. */
  public static function cancel():Void
  {
    dragging = false;
    activeLine = null;
  }

  public static inline function isDragging():Bool
  {
    return dragging;
  }
}
#end
