package funkin.input;

#if FEATURE_HAXEUI
import haxe.ui.backend.flixel.CursorHelper;
#end
#if (FEATURE_HAXEUI && !FLX_NO_MOUSE)
import lime.app.Application;
import lime.ui.MouseCursor;
import haxe.ui.backend.flixel.MouseHelper;
import haxe.ui.core.Screen;
import haxe.ui.dragdrop.DragManager;
import haxe.ui.events.MouseEvent;
#end
import lime.app.Future;
import openfl.display.BitmapData;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;

@:nullSafety
class Cursor
{
  /**
   * The current cursor mode.
   * Set this value to change the cursor graphic.
   */
  public static var cursorMode(default, set):Null<CursorMode> = null;

  /**
   * Show the cursor.
   */
  public static inline function show():Void
  {
    FlxG.mouse.visible = true;
    // Reset the cursor mode.
    Cursor.cursorMode = Default;
  }

  /**
   * Hide the cursor.
   */
  public static inline function hide():Void
  {
    FlxG.mouse.visible = false;
    // Reset the cursor mode.
    Cursor.cursorMode = null;
  }

  public static inline function toggle():Void
  {
    if (FlxG.mouse.visible)
    {
      hide();
    }
    else
    {
      show();
    }
  }

  // Static values get loaded before asset paths can be validated, so we skip that.
  static final CURSOR_DEFAULT_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-default'),
    scale: 1.0,
    offsetX: 0,
    offsetY: 0,
  };
  static var assetCursorDefault:Null<BitmapData> = null;
  static final CURSOR_CROSS_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-cross'),
    scale: 1.0,
    offsetX: 0,
    offsetY: 0,
  };
  static var assetCursorCross:Null<BitmapData> = null;
  static final CURSOR_ERASER_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-eraser'),
    scale: 1.0,
    offsetX: 0,
    offsetY: 0,
  };
  static var assetCursorEraser:Null<BitmapData> = null;
  static final CURSOR_GRABBING_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-grabbing'),
    scale: 1.0,
    offsetX: -8,
    offsetY: 0,
  };
  static var assetCursorGrabbing:Null<BitmapData> = null;
  static final CURSOR_HOURGLASS_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-hourglass'),
    scale: 1.0,
    offsetX: 0,
    offsetY: 0,
  };
  static var assetCursorHourglass:Null<BitmapData> = null;
  static final CURSOR_POINTER_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-pointer'),
    scale: 1.0,
    offsetX: -8,
    offsetY: 0,
  };
  static var assetCursorPointer:Null<BitmapData> = null;
  static final CURSOR_TEXT_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-text'),
    scale: 0.2,
    offsetX: 0,
    offsetY: 0,
  };
  static var assetCursorText:Null<BitmapData> = null;
  static final CURSOR_TEXT_VERTICAL_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-text-vertical'),
    scale: 0.2,
    offsetX: 0,
    offsetY: 0,
  };
  static var assetCursorTextVertical:Null<BitmapData> = null;
  static final CURSOR_ZOOM_IN_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-zoom-in'),
    scale: 1.0,
    offsetX: 0,
    offsetY: 0,
  };
  static var assetCursorZoomIn:Null<BitmapData> = null;
  static final CURSOR_ZOOM_OUT_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-zoom-out'),
    scale: 1.0,
    offsetX: 0,
    offsetY: 0,
  };
  static var assetCursorZoomOut:Null<BitmapData> = null;
  static final CURSOR_CROSSHAIR_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-crosshair'),
    scale: 1.0,
    offsetX: -16,
    offsetY: -16,
  };
  static var assetCursorCrosshair:Null<BitmapData> = null;
  static final CURSOR_CELL_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-cell'),
    scale: 1.0,
    offsetX: -16,
    offsetY: -16,
  };
  static var assetCursorCell:Null<BitmapData> = null;
  static final CURSOR_SCROLL_PARAMS:CursorParams = {
    graphic: Paths.image('ui/cursor/desktop/cursor-scroll'),
    scale: 0.2,
    offsetX: -15,
    offsetY: -15,
  };
  static var assetCursorScroll:Null<BitmapData> = null;

  static function set_cursorMode(value:Null<CursorMode>):Null<CursorMode>
  {
    if (value != null && cursorMode != value)
    {
      cursorMode = value;
      loadCursorGraphicSync(cursorMode);
    }
    return cursorMode;
  }

  /**
   * Return a list of all asset paths used by the cursor.
   *
   * @param type The type of asset to return a list of paths for.
   * @return The list of asset paths.
   */
  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    switch (type)
    {
      case IMAGE:
        return [
          CURSOR_DEFAULT_PARAMS.graphic,
          CURSOR_CROSS_PARAMS.graphic,
          CURSOR_ERASER_PARAMS.graphic,
          CURSOR_GRABBING_PARAMS.graphic,
          CURSOR_HOURGLASS_PARAMS.graphic,
          CURSOR_POINTER_PARAMS.graphic,
          CURSOR_TEXT_PARAMS.graphic,
          CURSOR_TEXT_VERTICAL_PARAMS.graphic,
          CURSOR_ZOOM_IN_PARAMS.graphic,
          CURSOR_ZOOM_OUT_PARAMS.graphic,
          CURSOR_CROSSHAIR_PARAMS.graphic,
          CURSOR_CELL_PARAMS.graphic,
          CURSOR_SCROLL_PARAMS.graphic,
        ];
      default:
        return [];
    }
  }

  /**
   * Loads the cursor graphic synchronously.
   *
   * @param value The cursor mode to load. If null, the cursor is unloaded.
   */
  static function loadCursorGraphicSync(?value:CursorMode):Void
  {
    applyCursorParams(value);
  }

  /**
   * Loads the cursor graphic asynchronously.
   *
   * @param value The cursor mode to load. If null, the cursor is unloaded.
   */
  static function loadCursorGraphicAsync(?value:CursorMode):Void
  {
    applyCursorParams(value, true);
  }

  static function applyCursorParams(mode:Null<CursorMode>, async:Bool = false)
  {
    if (mode == null)
    {
      FlxG.mouse.unload();
      return;
    }

    var data = switch (mode)
    {
      case Default:
        {
          cache: assetCursorDefault,
          params: CURSOR_DEFAULT_PARAMS,
          set: (bmp) -> assetCursorDefault = bmp
        };
      case Cross:
        {
          cache: assetCursorCross,
          params: CURSOR_CROSS_PARAMS,
          set: (bmp) -> assetCursorCross = bmp
        };
      case Eraser:
        {
          cache: assetCursorEraser,
          params: CURSOR_ERASER_PARAMS,
          set: (bmp) -> assetCursorEraser = bmp
        };
      case Grabbing:
        {
          cache: assetCursorGrabbing,
          params: CURSOR_GRABBING_PARAMS,
          set: (bmp) -> assetCursorGrabbing = bmp
        };
      case Hourglass:
        {
          cache: assetCursorHourglass,
          params: CURSOR_HOURGLASS_PARAMS,
          set: (bmp) -> assetCursorHourglass = bmp
        };
      case Pointer:
        {
          cache: assetCursorPointer,
          params: CURSOR_POINTER_PARAMS,
          set: (bmp) -> assetCursorPointer = bmp
        };
      case Text:
        {
          cache: assetCursorText,
          params: CURSOR_TEXT_PARAMS,
          set: (bmp) -> assetCursorText = bmp
        };
      case TextVertical:
        {
          cache: assetCursorTextVertical,
          params: CURSOR_TEXT_VERTICAL_PARAMS,
          set: (bmp) -> assetCursorTextVertical = bmp
        };
      case ZoomIn:
        {
          cache: assetCursorZoomIn,
          params: CURSOR_ZOOM_IN_PARAMS,
          set: (bmp) -> assetCursorZoomIn = bmp
        };
      case ZoomOut:
        {
          cache: assetCursorZoomOut,
          params: CURSOR_ZOOM_OUT_PARAMS,
          set: (bmp) -> assetCursorZoomOut = bmp
        };
      case Crosshair:
        {
          cache: assetCursorCrosshair,
          params: CURSOR_CROSSHAIR_PARAMS,
          set: (bmp) -> assetCursorCrosshair = bmp
        };
      case Cell:
        {
          cache: assetCursorCell,
          params: CURSOR_CELL_PARAMS,
          set: (bmp) -> assetCursorCell = bmp
        };
      case Scroll:
        {
          cache: assetCursorScroll,
          params: CURSOR_SCROLL_PARAMS,
          set: (bmp) -> assetCursorScroll = bmp
        };
      default:
        null;
    }

    if (data == null)
    {
      FlxG.mouse.unload();
      return;
    }

    @:privateAccess
    if (data.cache != null && !(data.cache.image == null && data.cache.__texture == null))
    {
      applyGraphic(data.cache, data.params);
      return;
    }

    if (async)
    {
      var future:Future<BitmapData> = Assets.loadBitmapData(data.params.graphic);
      future.onComplete((bmp:BitmapData) ->
      {
        data.set(bmp);
        applyGraphic(bmp, data.params);
      });
      future.onError(onCursorError.bind(mode));
    }
    else
    {
      var bitmapData:BitmapData = Assets.getBitmapData(data.params.graphic);
      data.set(bitmapData);
      applyGraphic(bitmapData, data.params);
    }
  }

  static inline function applyGraphic(graphic:BitmapData, params:CursorParams):Void
  {
    FlxG.mouse.load(graphic, params.scale, params.offsetX, params.offsetY);
  }

  static function onCursorError(cursorMode:CursorMode, error:String):Void
  {
    trace('Failed to load cursor graphic for cursor mode ' + cursorMode + ': ' + error);
  }

  #if FEATURE_HAXEUI
  /**
   * Registers funkin's branded cursor PNGs with HaxeUI and (on platforms with a
   * mouse) wires up the OS-cursor bridge for CSS names we don't ship a PNG for.
   * Call once at boot, after `Toolkit.init()`.
   */
  public static function setupHaxeUICursors():Void
  {
    CursorHelper.useCustomCursors = true;
    registerHaxeUICursor('default', CURSOR_DEFAULT_PARAMS);
    registerHaxeUICursor('cross', CURSOR_CROSS_PARAMS);
    registerHaxeUICursor('eraser', CURSOR_ERASER_PARAMS);
    registerHaxeUICursor('grabbing', CURSOR_GRABBING_PARAMS);
    registerHaxeUICursor('hourglass', CURSOR_HOURGLASS_PARAMS);
    registerHaxeUICursor('pointer', CURSOR_POINTER_PARAMS);
    registerHaxeUICursor('move', CURSOR_POINTER_PARAMS);
    registerHaxeUICursor('text', CURSOR_TEXT_PARAMS);
    registerHaxeUICursor('text-vertical', CURSOR_TEXT_VERTICAL_PARAMS);
    registerHaxeUICursor('zoom-in', CURSOR_ZOOM_IN_PARAMS);
    registerHaxeUICursor('zoom-out', CURSOR_ZOOM_OUT_PARAMS);
    registerHaxeUICursor('crosshair', CURSOR_CROSSHAIR_PARAMS);
    registerHaxeUICursor('cell', CURSOR_CELL_PARAMS);
    registerHaxeUICursor('scroll', CURSOR_SCROLL_PARAMS);

    #if !FLX_NO_MOUSE
    MouseHelper.notify(MouseEvent.MOUSE_MOVE, onMouseMoveSyncCursor, 5);
    MouseHelper.notify(MouseEvent.MOUSE_DOWN, onMouseButtonSyncCursor, 15);
    MouseHelper.notify(MouseEvent.MOUSE_UP, onMouseButtonSyncCursor, 15);
    #end
  }

  public static function registerHaxeUICursor(id:String, params:CursorParams):Void
  {
    var graphicPath:String = params.graphic.toString();
    CursorHelper.registerCursor(id, graphicPath, params.scale, params.offsetX, params.offsetY);
  }
  #end

  #if (FEATURE_HAXEUI && !FLX_NO_MOUSE)
  static final OS_CURSOR_MAP:Map<String, MouseCursor> = [
    "col-resize" => MouseCursor.RESIZE_WE,
    "ew-resize" => MouseCursor.RESIZE_WE,
    "row-resize" => MouseCursor.RESIZE_NS,
    "ns-resize" => MouseCursor.RESIZE_NS,
    "nesw-resize" => MouseCursor.RESIZE_NESW,
    "nwse-resize" => MouseCursor.RESIZE_NWSE,
    "wait" => MouseCursor.WAIT,
    "progress" => MouseCursor.WAIT_ARROW,
  ];
  static var lastResolvedCursor:Null<String> = null;
  static var wasDragging:Bool = false;

  static function onMouseButtonSyncCursor(e:MouseEvent):Void
  {
    var isDragging:Bool = DragManager.instance.isDragging;
    if (isDragging == wasDragging) return;
    wasDragging = isDragging;
    onMouseMoveSyncCursor(e);
  }

  static var cursorSyncQueued:Bool = false;

  static function onMouseMoveSyncCursor(_:MouseEvent):Void
  {
    if (cursorSyncQueued) return;
    cursorSyncQueued = true;
    FlxG.signals.postUpdate.addOnce(syncCursor);
  }

  static function syncCursor():Void
  {
    cursorSyncQueued = false;
    var name:String = "default";
    var components = Screen.instance.findComponentsUnderPoint(MouseHelper.currentWorldX, MouseHelper.currentWorldY);
    components.reverse();
    for (c in components)
    {
      if (c.style == null) c.validateNow();
      var cursor:Null<String> = c.style.cursor;
      if (cursor != null)
      {
        name = cursor;
        break;
      }
    }

    if (DragManager.instance.isDragging) name = "grabbing";

    Screen.instance.setCursor(name);

    if (name == lastResolvedCursor) return;
    lastResolvedCursor = name;
    applyCursor(name);
  }

  static function applyCursor(name:String):Void
  {
    var window = Application.current.window;
    var container = FlxG.mouse.cursorContainer;

    if (name == "none")
    {
      container.visible = false;
      window.cursor = cast null;
      return;
    }

    var osCursor:Null<MouseCursor> = OS_CURSOR_MAP.get(name);
    if (osCursor != null)
    {
      container.visible = false;
      window.cursor = osCursor;
      return;
    }

    if (CursorHelper.hasCursor(name) || openfl.Assets.exists(name))
    {
      container.visible = FlxG.mouse.visible;
      window.cursor = cast null;
      return;
    }

    container.visible = false;
    window.cursor = MouseCursor.DEFAULT;
  }
  #end
} // https://developer.mozilla.org/en-US/docs/Web/CSS/cursor

enum CursorMode
{
  Default;
  Cross;
  Eraser;
  Grabbing;
  Hourglass;
  Pointer;
  Text;
  TextVertical;
  ZoomIn;
  ZoomOut;
  Crosshair;
  Cell;
  Scroll;
}

/**
 * Static data describing how a cursor should be rendered.
 */
typedef CursorParams =
{
  graphic:AssetPath,
  scale:Float,
  offsetX:Int,
  offsetY:Int,
}
