package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.util.FlxColor;

/**
 * A rectangle drawn around the selected objects.
 */
class AssetEditorSelectionBox extends FlxTypedSpriteGroup<FlxSprite>
{
  static final BORDER_COLOR:FlxColor = 0xFF339933;
  static final FILL_COLOR:FlxColor = 0x4033FF33;

  var fill:FlxSprite;
  var top:FlxSprite;
  var bottom:FlxSprite;
  var left:FlxSprite;
  var right:FlxSprite;

  /**
   * Whether only the border is drawn, without the fill.
   */
  public var outlineOnly(default, set):Bool;

  function set_outlineOnly(value:Bool):Bool
  {
    fill.visible = !value;
    return outlineOnly = value;
  }

  public function new()
  {
    super();

    fill = buildPixel(FILL_COLOR);
    top = buildPixel(BORDER_COLOR);
    bottom = buildPixel(BORDER_COLOR);
    left = buildPixel(BORDER_COLOR);
    right = buildPixel(BORDER_COLOR);

    scrollFactor.set(0, 0);
  }

  function buildPixel(color:FlxColor):FlxSprite
  {
    var pixel:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
    pixel.color = color.rgb;
    pixel.alpha = color.alphaFloat;
    pixel.origin.set(0, 0);
    pixel.antialiasing = false;
    add(pixel);
    return pixel;
  }

  /**
   * Position the box, in screen pixels.
   */
  public function setRect(x:Float, y:Float, width:Float, height:Float):Void
  {
    x = Math.round(x);
    y = Math.round(y);
    width = Math.max(1, Math.round(width));
    height = Math.max(1, Math.round(height));

    place(fill, x, y, width, height);
    place(top, x, y, width, 1);
    place(bottom, x, y + height - 1, width, 1);
    place(left, x, y, 1, height);
    place(right, x + width - 1, y, 1, height);
  }

  static function place(pixel:FlxSprite, x:Float, y:Float, width:Float, height:Float):Void
  {
    pixel.setPosition(x, y);
    pixel.scale.set(width, height);
  }
}
#end
