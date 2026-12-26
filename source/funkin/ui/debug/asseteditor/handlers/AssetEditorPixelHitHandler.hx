package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.math.FlxPoint;
import funkin.graphics.FunkinSprite;
import haxe.io.Bytes;
import lime.graphics.Image;

/**
 * Which pixels of a texture aren't fully transparent, one bit each.
 */
typedef AssetEditorAlphaMask =
{
  var width:Int;
  var height:Int;
  var bits:Bytes;
}

/**
 * Tells which pixels of a sprite can be clicked in the Asset Editor.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorPixelHitHandler
{
  /**
   * The mask of each texture, by its key. `null` for textures which couldn't be read.
   */
  static var masks:Map<String, Null<AssetEditorAlphaMask>> = [];

  static var _point:FlxPoint = FlxPoint.get();

  /**
   * Whether a point on the screen, in game pixels, is on a visible pixel of a sprite.
   * Sprites which can't be checked count as hit.
   */
  public static function hitsVisiblePixel(state:AssetEditorState, sprite:FlxSprite, screenX:Float, screenY:Float):Bool
  {
    var funkinSprite:Null<FunkinSprite> = Std.downcast(sprite, FunkinSprite);
    if (funkinSprite != null && funkinSprite.isAnimate) return true;

    var frame:Null<FlxFrame> = sprite.frame;
    var graphic:Null<FlxGraphic> = sprite.graphic;
    if (frame == null || graphic == null || graphic.key == null) return true;

    // From the screen, to the editor's world, to the game camera, to the sprite's frame.
    var view = state.camView;
    var worldX:Float = (screenX - view.x) / view.zoom + view.scroll.x + view.viewMarginLeft;
    var worldY:Float = (screenY - view.y) / view.zoom + view.scroll.y + view.viewMarginTop;
    var gameX:Float = worldX - AssetEditorSelectionHandler.getGameViewOffsetX(state, sprite);
    var gameY:Float = worldY - AssetEditorSelectionHandler.getGameViewOffsetY(state, sprite);

    sprite.transformScreenToPixels(FlxPoint.weak(gameX, gameY), state.camGame, _point);
    var px:Float = _point.x;
    var py:Float = _point.y;
    if (px < 0 || py < 0 || px >= sprite.frameWidth || py >= sprite.frameHeight) return false;
    if (sprite.flipX) px = sprite.frameWidth - 1 - px;
    if (sprite.flipY) py = sprite.frameHeight - 1 - py;

    var mask:Null<AssetEditorAlphaMask> = getMask(graphic);
    if (mask == null) return true;

    // From the frame to the texture, where the frame can be packed rotated.
    var lx:Float = px - frame.offset.x;
    var ly:Float = py - frame.offset.y;
    var rect = frame.frame;
    var sx:Float = lx;
    var sy:Float = ly;
    if (frame.angle == FlxFrameAngle.ANGLE_90)
    {
      sx = ly;
      sy = rect.height - lx;
    }
    else if (frame.angle == FlxFrameAngle.ANGLE_NEG_90)
    {
      sx = rect.width - ly;
      sy = lx;
    }
    if (sx < 0 || sy < 0 || sx >= rect.width || sy >= rect.height) return false;

    var tx:Int = Std.int(rect.x + sx);
    var ty:Int = Std.int(rect.y + sy);
    if (tx < 0 || ty < 0 || tx >= mask.width || ty >= mask.height) return false;
    var index:Int = ty * mask.width + tx;
    return (mask.bits.get(index >> 3) & (1 << (index & 7))) != 0;
  }

  /**
   * The mask of a texture, read from its source image.
   */
  static function getMask(graphic:FlxGraphic):Null<AssetEditorAlphaMask>
  {
    var key:String = graphic.key;
    if (masks.exists(key)) return masks.get(key);

    var mask:Null<AssetEditorAlphaMask> = null;
    try
    {
      var bytes:Null<Bytes> = readSourceBytes(key);
      var image:Null<Image> = bytes != null ? Image.fromBytes(bytes) : null;
      if (image != null && image.width == graphic.width && image.height == graphic.height) mask = buildMask(image);
    }
    catch (e:Dynamic)
    {
      trace('AssetEditorPixelHitHandler - Could not read the image for "$key": $e');
    }
    masks.set(key, mask);
    return mask;
  }

  /**
   * The bytes of a texture's source image.
   */
  static function readSourceBytes(key:String):Null<Bytes>
  {
    final EXTERNAL_PREFIX:String = 'assetEditorProp:';
    #if sys
    if (key.startsWith(EXTERNAL_PREFIX))
    {
      var path:String = key.substr(EXTERNAL_PREFIX.length);
      return sys.FileSystem.exists(path) ? sys.io.File.getBytes(path) : null;
    }
    #end
    return openfl.utils.Assets.exists(key) ? openfl.utils.Assets.getBytes(key) : null;
  }

  static function buildMask(image:Image):Null<AssetEditorAlphaMask>
  {
    var data = image.data;
    if (data == null) return null;

    var width:Int = image.width;
    var height:Int = image.height;
    var bits:Bytes = Bytes.alloc((width * height + 7) >> 3);
    bits.fill(0, bits.length, 0);

    // 4 bytes a pixel, alpha last.
    var stride:Int = image.buffer.stride;
    for (y in 0...height)
    {
      var row:Int = (image.offsetY + y) * stride;
      for (x in 0...width)
      {
        if (data[row + (x + image.offsetX) * 4 + 3] == 0) continue;
        var index:Int = y * width + x;
        bits.set(index >> 3, bits.get(index >> 3) | (1 << (index & 7)));
      }
    }
    return {width: width, height: height, bits: bits};
  }

  /**
   * Forget every mask.
   */
  public static function clearMasks():Void
  {
    masks.clear();
  }
}
#end
