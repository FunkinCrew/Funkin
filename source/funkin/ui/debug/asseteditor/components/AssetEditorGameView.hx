package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import funkin.graphics.FunkinCamera;
import funkin.graphics.framebuffer.BitmapDataUtil;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DTextureFormat;
import openfl.filters.BitmapFilter;

/**
 * One of the textures the game view draws into.
 */
typedef AssetEditorGameViewTarget =
{
  var bitmap:Null<BitmapData>;

  /**
   * The bitmap with the filters applied, if there are any.
   */
  var filtered:Null<BitmapData>;

  /**
   * The graphic shown for this target.
   */
  var graphic:Null<FlxGraphic>;

  /**
   * The area of the world the camera showed when this was drawn.
   */
  var area:FlxRect;

  /**
   * The part of the bitmap the camera was drawn into, in pixels.
   */
  var drawnWidth:Int;

  var drawnHeight:Int;
}

/**
 * Shows the game camera in the Asset Editor by drawing it into a texture.
 */
@:access(openfl.display.BitmapData)
@:access(openfl.display3D.Context3D)
class AssetEditorGameView extends FlxSprite
{
  /**
   * The camera to show. It never draws onto the screen.
   */
  public var target(default, null):FunkinCamera;

  /**
   * How many texture pixels there are for each pixel of the camera.
   */
  public var resolution:Float = 1.0;

  /**
   * Filters applied to what the camera draws.
   */
  public var stageFilters:Array<BitmapFilter> = [];

  /**
   * Where in the world the top left of the camera is shown.
   */
  public var targetPosition:FlxPoint = FlxPoint.get();

  /**
   * The smallest the textures can be, in pixels.
   */
  public var capacityWidth:Int = 1;
  public var capacityHeight:Int = 1;

  /**
   * The part of the texture shown.
   */
  var shownClip:FlxRect = FlxRect.get();

  var targets:Array<AssetEditorGameViewTarget> = [newTarget(), newTarget()];

  /**
   * The index of the target being shown.
   */
  var front:Int = 0;

  /**
   * Bitmaps the filters work in.
   */
  var scratchA:Null<BitmapData> = null;
  var scratchB:Null<BitmapData> = null;

  public function new(target:FunkinCamera)
  {
    super();

    this.target = target;
    // Hidden, to only draw into this.
    // The camera's own buffer isn't used, since props with blend modes would read from the screen.
    target.flashSprite.visible = false;

    visible = false; // Shown once the camera has drawn something.
    FlxG.signals.postDraw.add(renderTarget);
  }

  static function newTarget():AssetEditorGameViewTarget
  {
    return {
      bitmap: null,
      filtered: null,
      graphic: null,
      area: FlxRect.get(),
      drawnWidth: 0,
      drawnHeight: 0
    };
  }

  /**
   * Draw the camera into the shown texture if it fits, or else into the other one.
   */
  function renderTarget():Void
  {
    if (!exists || target == null) return;
    target.flashSprite.visible = false;

    var width:Int = getDrawnWidth();
    var height:Int = getDrawnHeight();
    var textureWidth:Int = Std.int(Math.max(capacityWidth, width));
    var textureHeight:Int = Std.int(Math.max(capacityHeight, height));

    var filtering:Bool = stageFilters.length > 0;
    var drawIndex:Int = drawsInPlace() ? front : 1 - front;
    var drawTarget:AssetEditorGameViewTarget = targets[drawIndex];

    var bitmap:BitmapData = sizeBitmap(drawTarget.bitmap, textureWidth, textureHeight, drawTarget);
    drawTarget.bitmap = bitmap;
    BitmapDataUtil.drawCameraScreen(bitmap, target, true, false, true, false, width, height);

    var result:BitmapData = bitmap;
    if (filtering)
    {
      scratchA = sizeBitmap(scratchA, textureWidth, textureHeight);
      scratchB = sizeBitmap(scratchB, textureWidth, textureHeight);
      var filtered:BitmapData = sizeBitmap(drawTarget.filtered, textureWidth, textureHeight, drawTarget);
      drawTarget.filtered = filtered;
      result = BitmapDataUtil.applyShaderFilters(bitmap, stageFilters, scratchA, scratchB, filtered);
    }

    if (drawTarget.graphic == null || drawTarget.graphic.bitmap != result)
    {
      @:privateAccess
      var graphic:FlxGraphic = new FlxGraphic('assetEditorGameView$drawIndex', result);
      graphic.destroyOnNoUse = false;
      drawTarget.graphic = graphic;
    }

    drawTarget.area.set(targetPosition.x, targetPosition.y, target.width, target.height);
    drawTarget.drawnWidth = width;
    drawTarget.drawnHeight = height;

    front = drawIndex;
  }

  function getDrawnWidth():Int
  {
    return Std.int(Math.max(1, Math.round(target.width * resolution)));
  }

  function getDrawnHeight():Int
  {
    return Std.int(Math.max(1, Math.round(target.height * resolution)));
  }

  /**
   * Whether the camera can draw into the shown texture this frame.
   */
  function drawsInPlace():Bool
  {
    var shown:AssetEditorGameViewTarget = targets[front];
    var graphic:Null<FlxGraphic> = shown.graphic;
    var bitmap:Null<BitmapData> = shown.bitmap;
    if (graphic == null || bitmap == null) return false;
    return bitmap.width == Std.int(Math.max(capacityWidth, getDrawnWidth()))
      && bitmap.height == Std.int(Math.max(capacityHeight, getDrawnHeight()))
      && (graphic.bitmap == shown.filtered) == (stageFilters.length > 0);
  }

  /**
   * Show the target the camera draws into this frame.
   */
  public function showTarget():Void
  {
    var shown:AssetEditorGameViewTarget = targets[front];
    var graphic:Null<FlxGraphic> = shown.graphic;
    if (graphic == null)
    {
      visible = false;
      return;
    }

    if (drawsInPlace())
    {
      shown.area.set(targetPosition.x, targetPosition.y, target.width, target.height);
      shown.drawnWidth = getDrawnWidth();
      shown.drawnHeight = getDrawnHeight();
    }

    if (frames == null || this.graphic != graphic)
    {
      frames = graphic.imageFrame;
      shownClip.set(0, 0, 0, 0);
    }
    if (shownClip.width != shown.drawnWidth || shownClip.height != shown.drawnHeight)
    {
      shownClip.set(0, 0, shown.drawnWidth, shown.drawnHeight);
      clipRect = shownClip;
    }
    origin.set(0, 0);
    offset.set(0, 0);
    scale.set(shown.area.width / Math.max(1, shown.drawnWidth), shown.area.height / Math.max(1, shown.drawnHeight));
    setPosition(shown.area.x, shown.area.y);
    visible = true;
  }

  /**
   * Get a bitmap of the right size, replacing it if needed.
   * @param owner The target the bitmap belongs to.
   */
  static function sizeBitmap(bitmap:Null<BitmapData>, width:Int, height:Int, ?owner:AssetEditorGameViewTarget):BitmapData
  {
    if (bitmap != null && bitmap.width == width && bitmap.height == height) return bitmap;

    if (bitmap != null && owner != null && owner.graphic != null && owner.graphic.bitmap == bitmap) owner.graphic = null;
    disposeBitmap(bitmap);
    return createBitmap(width, height);
  }

  /**
   * Create a bitmap the camera and filters can draw into.
   */
  static function createBitmap(width:Int, height:Int):BitmapData
  {
    var context:Context3D = FlxG.stage.context3D;
    var bitmap:BitmapData = BitmapData.fromTexture(context.createRectangleTexture(width, height, Context3DTextureFormat.BGRA, true));

    var previousTarget = context.__state.renderToTexture;
    var previousDepthStencil = context.__state.renderToTextureDepthStencil;
    var previousAntiAlias = context.__state.renderToTextureAntiAlias;
    var previousSurface = context.__state.renderToTextureSurfaceSelector;

    context.setRenderToTexture(bitmap.getTexture(context), true);
    context.setScissorRectangle(null);
    context.clear(0, 0, 0, 0);

    if (previousTarget != null) context.setRenderToTexture(previousTarget, previousDepthStencil, previousAntiAlias, previousSurface);
    else
      context.setRenderToBackBuffer();

    return bitmap;
  }

  static function disposeBitmap(bitmap:Null<BitmapData>):Void
  {
    if (bitmap == null) return;
    if (bitmap.__texture != null) bitmap.__texture.dispose();
    bitmap.dispose();
  }

  override public function destroy():Void
  {
    FlxG.signals.postDraw.remove(renderTarget);

    frames = null;
    for (target in targets)
    {
      disposeBitmap(target.bitmap);
      disposeBitmap(target.filtered);
      target.bitmap = null;
      target.filtered = null;
      target.graphic = null;
      target.area.put();
    }
    targetPosition.put();
    clipRect = null;
    shownClip.put();
    disposeBitmap(scratchA);
    disposeBitmap(scratchB);
    scratchA = null;
    scratchB = null;

    super.destroy();
  }
}
#end
