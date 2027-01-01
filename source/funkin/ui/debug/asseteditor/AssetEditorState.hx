package funkin.ui.debug.asseteditor;

#if FEATURE_ASSET_EDITOR
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.sound.FlxSound;
import flixel.graphics.FlxGraphic;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.input.keyboard.FlxKey;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.system.FlxAssets.FlxShader;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.util.FlxSort;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterData;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.stage.StageData;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.group.FunkinGroup;
import funkin.input.Cursor;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.stage.Stage;
import funkin.play.stage.StageProp;
import funkin.save.Save;
import funkin.ui.debug.asseteditor.AssetEditorObject.AssetEditorObjectCategory;
import funkin.ui.debug.asseteditor.commands.AssetEditorCommand;
import funkin.ui.debug.asseteditor.commands.CreateCharacterCommand;
import funkin.ui.debug.asseteditor.components.AssetEditorGameView;
import funkin.ui.debug.asseteditor.components.AssetEditorNewCharacterDialog;
import funkin.ui.debug.asseteditor.components.AssetEditorNewNoteStyleDialog;
import funkin.ui.debug.asseteditor.components.AssetEditorNewPropDialog;
import funkin.ui.debug.asseteditor.components.AssetEditorNewStageDialog;
import funkin.ui.debug.asseteditor.components.AssetEditorPreferencesDialog;
import funkin.ui.debug.asseteditor.components.AssetEditorSelectionBox;
import funkin.ui.debug.asseteditor.components.AssetEditorSelectionShader;
import funkin.ui.debug.asseteditor.components.AssetEditorUserGuideDialog;
import funkin.ui.debug.asseteditor.components.AssetEditorWelcomeDialog;
import funkin.ui.debug.asseteditor.handlers.AssetEditorPixelHitHandler;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorObjectsToolbox;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorTheme;
import funkin.ui.debug.charting.util.ChartEditorScaleMode;
import funkin.ui.haxeui.components.editors.camera.CameraViewportEvent;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import funkin.util.HaxeUIFocusUtil;
import funkin.util.HaxeUITextHistory;
import funkin.util.InputUtil;
import funkin.util.MouseUtil;
import funkin.util.PlatformUtil;
import funkin.util.SortUtil;
import funkin.util.WindowUtil;
import haxe.io.Path;
import haxe.ui.Toolkit;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.windows.WindowManager;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.tooltips.ToolTipManager;
import haxe.ui.events.KeyboardEvent;
import haxe.ui.events.MenuEvent;
import haxe.ui.events.MouseEvent;
import haxe.ui.events.UIEvent;
import haxe.ui.focus.FocusManager;
import openfl.display.BitmapData;
import openfl.filters.BitmapFilter;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
 * An editor for stage and character assets.
 */
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/asset-editor/main-view.xml'))
class AssetEditorState extends UIState
{
  public static final ASSET_EDITOR_TOOLBOX_OBJECTS:String = 'objects';
  public static final ASSET_EDITOR_TOOLBOX_PROPERTIES:String = 'properties';

  /**
   * To compensate for the two side panels.
   */
  public static final UI_SCALE_FACTOR:Float = 0.84375;

  /**
   * The z-index of the character placement preview.
   */
  public static final PLACEMENT_GHOST_Z_INDEX:Int = 1000;

  /**
   * The size of the checkerboard cells, in world units.
   */
  static final CHECKERBOARD_CELL_SIZE:Int = 32;

  /**
   * The size the checkerboard texture is kept close to, in pixels.
   */
  static final CHECKERBOARD_TILE_SIZE:Int = 512;

  static final CHECKERBOARD_COLOR_A:Int = 0xFFE7E6E6;
  static final CHECKERBOARD_COLOR_B:Int = 0xFFD9D5D5;
  static final CHECKERBOARD_DARK_COLOR_A:Int = 0xFF2E2E33;
  static final CHECKERBOARD_DARK_COLOR_B:Int = 0xFF26262A;
  static final MIN_ZOOM:Float = 0.1;
  static final MAX_ZOOM:Float = 10.0;

  /**
   * The editor's main view.
   */
  static final MAX_GAME_VIEW_MARGIN:Float = 4.0;

  /**
   * The game camera's size changes in steps of this many pixels.
   */
  static final GAME_VIEW_SIZE_STEP:Int = 512;

  /**
   * The most texture pixels the game view draws for each world pixel.
   */
  static final GAME_VIEW_RESOLUTION:Float = 1.0;

  static final GAME_CAMERA_PREVIEW_COLOR:Int = 0xFF3C8DF0;

  /**
   * How thick the game camera preview's outline is, in screen pixels.
   */
  static final GAME_CAMERA_PREVIEW_THICKNESS:Float = 3;

  /**
   * How close the dragged game camera has to be to a character's focus point to snap to it, in screen pixels.
   */
  static final GAME_CAMERA_SNAP_DISTANCE:Float = 160;

  static final GAME_CAMERA_HINT_ALPHA:Float = 0.35;

  /**
   * The characters outlined in the game camera preview, and their colors.
   */
  static final GAME_CAMERA_HINT_TYPES:Array<CharacterType> = [DAD, GF, BF];

  static final GAME_CAMERA_HINT_COLORS:Array<Int> = [0xFF9B4DE0, 0xFFC2185B, 0xFF2F6FE0];


  static final GAME_CAMERA_DIM_ALPHA:Float = 0.45;
  static final GAME_CAMERA_DIM_FADE_TIME:Float = 0.15;
  static final GAME_CAMERA_DIM_REACH:Float = 100000;

  /**
   * How far the "Snapping to" label is from the mouse, in screen pixels.
   */
  static final GAME_CAMERA_SNAP_LABEL_OFFSET:Float = 18;

  /**
   * How much of the space between the toolboxes a fitted object fills.
   */
  static final VIEW_FIT_MARGIN:Float = 0.9;

  /**
   * How far outside the game camera's area a prop can be and still count as part of the stage, as a part of that area's size.
   */
  static final STAGE_FIT_REACH:Float = 0.5;

  var theme:ChartEditorTheme = ChartEditorTheme.Light;

  /**
   * How large the editor is drawn.
   */
  public var uiScale(default, set):Float = 1.45;

  var uiScaleDirty:Bool = false;

  function set_uiScale(value:Float):Float
  {
    value = FlxMath.bound(value, ChartEditorScaleMode.MIN_UI_SCALE, ChartEditorScaleMode.MAX_UI_SCALE);
    if (value != uiScale) uiScaleDirty = true;
    return uiScale = value;
  }

  // Cameras
  var gameplayWidth:Float = 1280;
  var gameplayHeight:Float = 720;
  var camHUD:FlxCamera;
  var camGame:FunkinCamera;

  /**
   * Where the game camera stays this frame.
   */
  var gameScroll:FlxPoint = FlxPoint.get();

  /**
   * Where the game's own camera would be. Parallax is drawn from here.
   */
  var gameCameraScroll:FlxPoint = FlxPoint.get();

  var parallaxSprites:Array<FlxSprite> = [];

  /**
   * The x and y each sprite in `parallaxSprites` had before parallax moved it.
   */
  var parallaxPositions:Array<Float> = [];

  /**
   * The editor's camera.
   */
  var camView:FunkinCamera;

  /**
   * Draws what the game camera sees into the editor's view.
   */
  var gameView:AssetEditorGameView;

  /**
   * Whether the game camera is shown and can be dragged.
   */
  var gameCameraShown:Bool = false;

  /**
   * Where the game camera is centered, or `null`.
   */
  var gameCameraFocus:Null<FlxPoint> = null;

  /**
   * The character the game camera is on, or `null` if it was dragged off them.
   */
  var gameCameraFocusType:Null<CharacterType> = null;

  /**
   * Where the focus point of `gameCameraFocusType` was, relative to where the stage puts them.
   */
  var gameCameraFocusRelative:Null<FlxPoint> = null;

  /**
   * The stage the game camera was dragged on.
   */
  var gameCameraFocusStageId:Null<String> = null;

  /**
   * How far the dragged game camera's focus is from the mouse.
   */
  var gameCameraDragOffset:Null<FlxPoint> = null;

  /**
   * Whether the viewport pan started while the game camera was dragged.
   */
  var viewportPanBlocked:Bool = false;

  /**
   * Whether the viewport is being panned.
   */
  var viewportPanning:Bool = false;


  // Feedback

  /**
   * The sounds played this frame.
   */
  var soundsPlayedThisFrame:Array<String> = [];

  /**
   * The cursor the viewport shows, or `null` for the default one.
   */
  var viewportCursor:Null<String> = null;

  /**
   * The cursor for what's under the mouse.
   */
  var viewportHoverCursor:Null<String> = null;

  /**
   * Whether the viewport's cursor has to be set again.
   */
  var viewportCursorDirty:Bool = true;

  /**
   * The edges of the game camera preview.
   */
  var gameCameraPreviewLines:Array<FlxSprite> = [];

  /**
   * The edges of the game camera preview's snap hints.
   */
  var gameCameraHintLines:Array<Array<FlxSprite>> = [];

  /**
   * Darken everything around the game camera while it's dragged.
   */
  var gameCameraDimSprites:Array<FlxSprite> = [];

  /**
   * How dark `gameCameraDimSprites` are.
   */
  var gameCameraDimAlpha:Float = 0;

  /**
   * The focus point the dragged game camera snaps to.
   */
  var gameCameraSnapHint:Null<FlxPoint> = null;

  /**
   * The character `gameCameraSnapHint` belongs to.
   */
  var gameCameraSnapHintType:Null<CharacterType> = null;

  /**
   * The label for the character the game camera will snap to.
   */
  var gameCameraSnapLabel:FlxText;

  // Viewport
  var checkerboard:FlxBackdrop;
  var checkerboardCellPixels:Int = 0;

  /**
   * Where the view is headed.
   */
  var goToPoint:FlxPoint = new FlxPoint();

  var _cameraTarget:FlxPoint = new FlxPoint();

  /**
   * Whether every sprite is drawn with a scroll factor of 1.
   */
  var ignoreScrollFactors:Bool = false;

  /**
   * The real scroll factor of each sprite, while scroll factors are ignored.
   */
  var originalScrollFactors:Map<FlxSprite, FlxPoint> = new Map<FlxSprite, FlxPoint>();

  // HaxeUI
  var criticalFailure:Bool = false;
  var activeToolboxes:Map<String, Dialog> = new Map<String, Dialog>();

  // Objects
  var objectLayer:FlxTypedGroup<FlxSprite>;
  var placedObjects:Array<AssetEditorObject> = [];

  var createdNoteStyles:Map<String, AssetEditorObject> = [];
  var removedObjects:Array<AssetEditorObject> = [];
  var nextObjectZIndex:Int = 0;

  // Stages
  var stageCameraFilters:Map<String, Array<BitmapFilter>> = [];
  var stageStepTime:Float = 0;
  var stageStep:Int = 0;
  var stageCharacterIds:Map<String, Array<String>> = [];
  var stageCharacterScales:Map<BaseCharacter, Float> = [];
  var stageOpponentFocus:Map<String, FlxPoint> = [];

  var stageFocusOffsets:Map<String, FlxPoint> = [];
  var stageDataBackups:Map<String, String> = [];

  /**
   * Stages made with New Stage.
   */
  var createdStageIds:Array<String> = [];

  /**
   * The asset path each prop sprite was last loaded from.
   */
  var propTextures:Map<StageProp, String> = [];

  /**
   * The texture atlas settings each prop sprite was last given, as JSON.
   */
  var propAtlasSettings:Map<StageProp, String> = [];

  /**
   * The animation data each prop sprite was last given.
   */
  var propAnimations:Map<StageProp, Array<AnimationData>> = [];

  /**
   * Sprites of props taken off the stage, kept for undo.
   */
  var removedPropSprites:Array<StageProp> = [];

  /**
   * The keys of the images loaded from disk for props.
   */
  var externalPropGraphicKeys:Array<String> = [];

  /**
   * Spritesheets and texture atlases loaded from disk for animated props, by path.
   */
  var externalPropTextures:Map<String, AssetEditorCharacterTexture> = [];

  /**
   * The prop copied from the Build tab.
   */
  var copiedStageProp:Null<StageDataProp> = null;

  /**
   * Props locked from the Build tab.
   */
  var lockedProps:Array<funkin.play.stage.StageProp> = [];

  // Build tab dragging

  /**
   * The stage character being dragged in the Build tab.
   */
  var buildDragType:Null<CharacterType> = null;

  /**
   * Where the mouse was in the world when the drag started.
   */
  var buildDragStart:FlxPoint = FlxPoint.get();

  /**
   * Where the mouse was on the screen when the drag started, in game pixels.
   */
  var buildDragScreenStart:FlxPoint = FlxPoint.get();

  /**
   * Whether the mouse moved far enough from where it was pressed for the drag to move anything.
   */
  var buildDragMoved:Bool = false;

  /**
   * Where the stage put the character when the drag started.
   */
  var buildDragOrigin:Array<Float> = [0, 0];

  /**
   * The stage's data before the drag.
   */
  var buildDragBefore:Null<StageData> = null;

  /**
   * The index of the prop being dragged in the Build tab, or `-1` for none.
   */
  var buildDragPropIndex:Int = -1;

  /**
   * The prop's data before the drag.
   */
  var buildDragPropBefore:Null<StageDataProp> = null;

  /**
   * The character being moved in the Metadata tab.
   */
  var moveDragObject:Null<AssetEditorObject> = null;

  /**
   * The character's data before the drag, when dragging a character on a stage changes its offset.
   */
  var moveDragOffsetBefore:Null<CharacterData> = null;

  // Selection dither
  var selectionShader:AssetEditorSelectionShader = new AssetEditorSelectionShader();
  var selectionGhost:FlxSprite;
  var selectionAtlasShader:AssetEditorSelectionShader = new AssetEditorSelectionShader(false);

  /**
   * The texture atlas prop wearing `selectionAtlasShader`, and the shader it had before.
   */
  var ditheredAtlasProp:Null<FunkinSprite> = null;

  var ditheredAtlasPreviousShader:Null<FlxShader> = null;

  // Character placement
  var placementGhost:Null<BaseCharacter> = null;
  var placingCharacterId:Null<String> = null;
  var placementRequest:Int = 0;

  // Loading
  var pendingLoads:Int = 0;

  /**
   * How long something has been loading.
   */
  var loadingElapsed:Float = 0;

  var loadingThrobber:Null<FunkinSprite> = null;
  var loadingCamera:Null<FunkinCamera> = null;

  /**
   * Work left to do for what's loading. One step runs each frame.
   */
  var loadingSteps:Array<Void->Void> = [];

  /**
   * Counts up with each stage load. Only the newest load finishes.
   */
  var stageLoadRequest:Int = 0;

  // Character data
  var characterDataBackups:Map<String, CharacterData> = [];
  var createdCharacterTextures:Map<String, AssetEditorCharacterTexture> = [];
  var createdCharacterExtraTextures:Map<String, Array<AssetEditorCharacterTexture>> = [];
  var savedCreatedCharacters:Map<String, Bool> = [];

  /**
   * Variations made in the editor.
   */
  var createdVariations:Map<String, Bool> = [];
  var characterSavePaths:Map<String, String> = [];

  var noteStyleSavePaths:Map<String, String> = [];

  /**
   * Whether something changed since the last backup.
   */
  var autoSaveDirty:Bool = false;

  /**
   * Counts down to the next auto-save, once something changed.
   */
  var autoSaveTimer:Null<flixel.util.FlxTimer> = null;

  var openedTextureAssetPaths:Map<String, String> = [];
  var stageSavePaths:Map<String, String> = [];
  var characterBaselineJson:Map<String, String> = [];
  var characterUnsaved:Map<String, Bool> = [];

  // Previewing and onion skinning
  var previewCharacterId:Null<String> = null;
  var previewAnimationName:Null<String> = null;
  var onionSkinEnabled:Bool = false;
  var onionSkinCharacter:Null<BaseCharacter> = null;
  var onionSkinStage:Null<Stage> = null;
  var onionSkinAnimations:Map<String, String> = [];

  // Dialogs
  var userGuideDialog:Null<AssetEditorUserGuideDialog> = null;
  var newCharacterDialog:Null<AssetEditorNewCharacterDialog> = null;
  var newNoteStyleDialog:Null<AssetEditorNewNoteStyleDialog> = null;
  var newPropDialog:Null<AssetEditorNewPropDialog> = null;
  var newStageDialog:Null<AssetEditorNewStageDialog> = null;
  var welcomeDialog:Null<AssetEditorWelcomeDialog> = null;
  var preferencesDialog:Null<AssetEditorPreferencesDialog> = null;
  var isModalDialogOpen(get, never):Bool;

  function get_isModalDialogOpen():Bool
  {
    return userGuideDialog != null || newCharacterDialog != null || newNoteStyleDialog != null || newPropDialog != null || newStageDialog != null || welcomeDialog != null;
  }

  // History
  var undoHistory:Array<AssetEditorCommand> = [];
  var redoHistory:Array<AssetEditorCommand> = [];
  var commandHistoryDirty:Bool = true;

  // Selection
  var selectedObjects:Array<AssetEditorObject> = [];

  /**
   * The boxes around the selected objects.
   */
  var selectionSquares:FlxTypedGroup<AssetEditorSelectionBox>;

  var selectionBoxSprite:Null<AssetEditorSelectionBox> = null;
  var selectionBoxStartPos:Null<FlxPoint> = null;
  var isDoubleClick:Bool = false;
  var lastClickTime:Float = -1;
  var lastClickX:Float = 0;
  var lastClickY:Float = 0;
  var isDraggingOffset:Bool = false;

  var isTextInputFocused(get, never):Bool;

  function get_isTextInputFocused():Bool
  {
    return HaxeUIFocusUtil.isTextInputFocused();
  }

  /**
   * Whether a text field had focus at the start of the last update.
   */
  var textInputWasFocused:Bool = false;

  var isCursorOverHaxeUI(get, never):Bool;

  var cursorOverHaxeUITicks:Float = -1;
  var cursorOverHaxeUIX:Float = 0;
  var cursorOverHaxeUIY:Float = 0;
  var cursorOverHaxeUI:Bool = false;

  function get_isCursorOverHaxeUI():Bool
  {
    var x:Float = Screen.instance.currentMouseX;
    var y:Float = Screen.instance.currentMouseY;
    var ticks:Float = FlxG.game.ticks;
    if (ticks != cursorOverHaxeUITicks || x != cursorOverHaxeUIX || y != cursorOverHaxeUIY)
    {
      cursorOverHaxeUITicks = ticks;
      cursorOverHaxeUIX = x;
      cursorOverHaxeUIY = y;
      cursorOverHaxeUI = Screen.instance.hasSolidComponentUnderPoint(x, y);
    }
    return cursorOverHaxeUI;
  }

  /**
   * What to open the Asset Editor with.
   */
  var params:Null<AssetEditorParams>;

  public function new(?params:AssetEditorParams)
  {
    super();
    this.params = params;
  }

  override public function create():Void
  {
    polymod.hscript._internal.Interp.nullSafeAccess = true;
    WindowManager.instance.reset();

    FlxG.sound.music?.stop();
    WindowUtil.setWindowTitle("Friday Night Funkin\' Asset Editor");

    FlxG.autoPause = false;

    uiScale = Save.instance.chartEditorUIScale.value;
    theme = Save.instance.chartEditorTheme.value;

    gameplayWidth = FlxG.width;
    gameplayHeight = FlxG.height;
    ChartEditorScaleMode.apply(uiScale * UI_SCALE_FACTOR);
    uiScaleDirty = false;
    FlxG.signals.preStateSwitch.add(restoreScaleMode);

    camView = new FunkinCamera('assetEditorView');

    camGame = new FunkinCamera('assetEditorGame', 0, 0, Std.int(gameplayWidth), Std.int(gameplayHeight), 1);
    camGame.bgColor = 0x00000000;
    resetGameCamera();

    camHUD = new FunkinCamera();
    camHUD.bgColor.alpha = 0;

    FlxG.cameras.reset(camView);
    FlxG.cameras.add(camGame, true);
    FlxG.cameras.add(camHUD, false);
    FlxG.cameras.setDefaultDrawTarget(camView, false);

    // OpenFL hit tests every camera's drawn quads on each mouse move, which is slow.
    // Flixel and HaxeUI read the mouse from the stage instead.
    for (camera in [camView, camGame, camHUD])
    {
      camera.flashSprite.mouseEnabled = false;
      camera.flashSprite.mouseChildren = false;
    }

    persistentUpdate = false;

    super.create();
    root.scrollFactor.set();
    root.cameras = [camHUD];
    root.width = FlxG.width;
    root.height = FlxG.height;

    menubar.height = 35;

    WindowManager.instance.container = root;
    Screen.instance.addComponent(root);

    buildCheckerboard();
    buildGameView();
    buildGameCameraPreview();

    objectLayer = new FlxTypedGroup<FlxSprite>();
    objectLayer.cameras = [camGame];
    add(objectLayer);

    this.initSelection();
    this.setupNotifications();
    this.setupAutoSave();
    this.setupLoadingThrobber();

    Cursor.show();
    FunkinSound.playMusicTrack(Paths.music('ui/editors/chart-editor/artistic-expression'), {
      volume: 0.0
    });
    if (Save.instance.chartEditorThemeMusic.value) FlxG.sound.music.fadeIn(10, 0, 1);

    mainView.registerEvent(CameraViewportEvent.ZOOM, onViewportZoom);
    mainView.registerEvent(CameraViewportEvent.PAN_START, onViewportPanStart);
    mainView.registerEvent(CameraViewportEvent.PAN, onViewportPan);
    mainView.registerEvent(CameraViewportEvent.PAN_END, onViewportPanEnd);
    mainView.registerEvent(CameraViewportEvent.GESTURE_PAN, onViewportGesturePan);

    Screen.instance.registerEvent(KeyboardEvent.KEY_DOWN, onScreenKeyDown);

    menubarItemExit.shortcutText = ctrlOrCmd('Q');
    menubarItemSave.shortcutText = ctrlOrCmd('S');
    menubarItemSaveAs.shortcutText = ctrlOrCmd('Shift+S');
    menubarItemUndo.shortcutText = ctrlOrCmd('Z');
    menubarItemRedo.shortcutText = ctrlOrCmd('Y');
    menubarItemResetCameraScroll.shortcutText = ctrlOrCmd('R');
    menubarItemResetCameraZoom.shortcutText = ctrlOrCmd('G');
    this.populateOpenRecentMenu();

    menubar.registerEvent(UIEvent.BEFORE_CLOSE, onMenuBeforeClose);
    menubar.registerEvent(MenuEvent.MENU_OPENED, function(event:MenuEvent)
    {
      var menu:Null<Menu> = event.menu;
      if (menu != null && !menu.hasEvent(UIEvent.BEFORE_CLOSE, onMenuBeforeClose)) menu.registerEvent(UIEvent.BEFORE_CLOSE, onMenuBeforeClose);
    });

    menubarItemIgnoreScrollFactors.onChange = event -> setIgnoreScrollFactors(event.value);
    menubarItemShowGameCamera.onChange = event -> gameCameraShown = event.value;

    Toolkit.callLater(() ->
    {
      @:nullSafety(Off)
      {
        final f = FocusManager.instance.focus;
        if (f != null) f.focus = false;
      }

      onResetCameraZoom(null);
      onResetCameraScroll(null);
      _cameraTarget.copyFrom(goToPoint);

      // The toolboxes are always open, pinned to the sides.
      this.setToolboxState(ASSET_EDITOR_TOOLBOX_OBJECTS, true);
      this.setToolboxState(ASSET_EDITOR_TOOLBOX_PROPERTIES, true);

      // A file opened from outside the game goes first.
      var openPath:Null<String> = params?.openPath;
      if (openPath != null && this.openFile(openPath)) return;
      openWelcomeDialog();
    });
  }

  function buildCheckerboard():Void
  {
    checkerboard = new FlxBackdrop();
    checkerboard.cameras = [camView];
    checkerboard.zIndex = -1000;
    checkerboard.antialiasing = false;
    add(checkerboard);

    updateCheckerboardResolution();
  }

  /**
   * Put the game camera back where it belongs.
   */
  function resetGameCamera():Void
  {
    if (camGame.zoom != 1) camGame.zoom = 1;
    camGame.scroll.copyFrom(gameScroll);
  }

  /**
   * Size and place the game camera so it covers what the editor's view shows.
   */
  function updateGameCamera():Void
  {
    var capacityWidth:Int = Std.int(Math.ceil(getGameViewSize(gameplayWidth * MAX_GAME_VIEW_MARGIN) * GAME_VIEW_RESOLUTION));
    var capacityHeight:Int = Std.int(Math.ceil(getGameViewSize(gameplayHeight * MAX_GAME_VIEW_MARGIN) * GAME_VIEW_RESOLUTION));
    gameView.capacityWidth = capacityWidth;
    gameView.capacityHeight = capacityHeight;

    var width:Int = getGameViewSize(camView.width / camView.zoom);
    var height:Int = getGameViewSize(camView.height / camView.zoom);
    if (width != camGame.width || height != camGame.height) camGame.setSize(width, height);
    gameView.resolution = Math.min(GAME_VIEW_RESOLUTION, Math.min(capacityWidth / width, capacityHeight / height));

    // Centered on the middle of the editor's view.
    gameScroll.set(camView.scroll.x + (camView.width - camGame.width) / 2, camView.scroll.y + (camView.height - camGame.height) / 2);
    var stageId:Null<String> = this.getLoadedStage()?.id;
    if (stageId != gameCameraFocusStageId)
    {
      gameCameraFocusStageId = stageId;
      gameCameraFocus?.put();
      gameCameraFocus = null;
      attachGameCamera(null);
    }
    followGameCameraCharacter();
    getGameCameraFocus(gameCameraScroll).subtract(gameplayWidth / 2, gameplayHeight / 2);
    resetGameCamera();
    gameView.targetPosition.copyFrom(gameScroll);
  }

  /**
   * A size for the game camera along one axis, rounded up to `GAME_VIEW_SIZE_STEP`.
   */
  function getGameViewSize(size:Float):Int
  {
    return Std.int(Math.max(GAME_VIEW_SIZE_STEP, Math.ceil(size / GAME_VIEW_SIZE_STEP) * GAME_VIEW_SIZE_STEP));
  }

  /**
   * Apply each sprite's scroll factor from where the game's camera would be.
   */
  function applyParallax():Void
  {
    var offsetX:Float = gameCameraScroll.x - camGame.scroll.x;
    var offsetY:Float = gameCameraScroll.y - camGame.scroll.y;
    for (object in placedObjects)
    {
      if (object.parentStage == null) applySpriteParallax(object.sprite, offsetX, offsetY);
    }
  }

  function applySpriteParallax(sprite:FlxSprite, offsetX:Float, offsetY:Float):Void
  {
    var members:Null<Array<FlxSprite>> = getGroupMembers(sprite);
    if (members != null)
    {
      for (member in members)
      {
        if (member != null) applySpriteParallax(member, offsetX, offsetY);
      }
      return;
    }

    if (sprite.scrollFactor.x == 1 && sprite.scrollFactor.y == 1) return;
    parallaxSprites.push(sprite);
    parallaxPositions.push(sprite.x);
    parallaxPositions.push(sprite.y);
    sprite.x += offsetX * (1 - sprite.scrollFactor.x);
    sprite.y += offsetY * (1 - sprite.scrollFactor.y);
  }

  /**
   * The sprites in a sprite group, or `null` if the sprite isn't one.
   */
  static function getGroupMembers(sprite:FlxSprite):Null<Array<FlxSprite>>
  {
    if (Std.isOfType(sprite, FlxTypedSpriteGroup)) return (cast sprite : FlxTypedSpriteGroup<FlxSprite>).members;
    if (Std.isOfType(sprite, FunkinGroup)) return (cast sprite : FunkinGroup<FlxSprite>).children;
    return null;
  }

  /**
   * Put the sprites moved by `applyParallax()` back.
   */
  function restoreParallax():Void
  {
    for (i in 0...parallaxSprites.length)
    {
      parallaxSprites[i].x = parallaxPositions[i * 2];
      parallaxSprites[i].y = parallaxPositions[i * 2 + 1];
    }
    parallaxSprites.resize(0);
    parallaxPositions.resize(0);
  }

  function buildGameView():Void
  {
    gameView = new AssetEditorGameView(camGame);
    gameView.resolution = GAME_VIEW_RESOLUTION;
    gameView.cameras = [camView];
    gameView.antialiasing = true;
    add(gameView);

    selectionGhost = new FlxSprite();
    selectionGhost.cameras = [camView];
    selectionGhost.shader = selectionShader;
    selectionGhost.visible = false;
    add(selectionGhost);
  }

  function buildGameCameraPreview():Void
  {
    for (_ in 0...4)
    {
      var dim:FlxSprite = new FlxSprite().makeGraphic(1, 1, 0xFF000000);
      dim.origin.set(0, 0);
      dim.cameras = [camView];
      dim.visible = false;
      gameCameraDimSprites.push(dim);
      add(dim);
    }

    for (color in GAME_CAMERA_HINT_COLORS)
    {
      var lines:Array<FlxSprite> = [for (_ in 0...4) makeGameCameraLine(color)];
      for (line in lines) line.alpha = GAME_CAMERA_HINT_ALPHA;
      gameCameraHintLines.push(lines);
    }
    for (_ in 0...4) gameCameraPreviewLines.push(makeGameCameraLine(GAME_CAMERA_PREVIEW_COLOR));

    gameCameraSnapLabel = new FlxText(0, 0, 0, '', 16);
    gameCameraSnapLabel.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2);
    gameCameraSnapLabel.color = GAME_CAMERA_PREVIEW_COLOR;
    gameCameraSnapLabel.cameras = [camHUD];
    gameCameraSnapLabel.visible = false;
    @:privateAccess
    var rootIndex:Int = members.indexOf(cast root);
    if (rootIndex >= 0) insert(rootIndex, gameCameraSnapLabel);
    else
      add(gameCameraSnapLabel);
  }

  function makeGameCameraLine(color:Int):FlxSprite
  {
    var line:FlxSprite = new FlxSprite().makeGraphic(1, 1, color);
    line.origin.set(0, 0);
    line.cameras = [camView];
    line.visible = false;
    add(line);
    return line;
  }

  /**
   * Where the game's camera is centered.
   */
  function getGameCameraFocus(result:FlxPoint):FlxPoint
  {
    var focus:Null<FlxPoint> = gameCameraFocus;
    if (focus != null) return result.copyFrom(focus);

    var stage:Null<AssetEditorObject> = this.getLoadedStage();
    var opponent:Null<FlxPoint> = stage != null ? this.getCharacterFocus(cast stage.sprite, stage.id, DAD) : null;
    if (opponent == null) return result.set(gameplayWidth / 2, gameplayHeight / 2);
    gameCameraFocus = FlxPoint.get(opponent.x, opponent.y);
    attachGameCamera(DAD);
    return result.copyFrom(opponent);
  }

  /**
   * Keep the game camera on a character, so it moves when their camera offsets change.
   * @param type The character, or `null` to stop following one.
   */
  function attachGameCamera(type:Null<CharacterType>):Void
  {
    gameCameraFocusType = type;
    gameCameraFocusRelative?.put();
    gameCameraFocusRelative = type != null ? getGameCameraRelativeFocus(type) : null;
  }

  /**
   * Where a character's focus point is, relative to where the stage puts them, or `null` if they aren't on the stage.
   */
  function getGameCameraRelativeFocus(type:CharacterType):Null<FlxPoint>
  {
    var stage:Null<AssetEditorObject> = this.getLoadedStage();
    if (stage == null) return null;
    var focus:Null<FlxPoint> = this.getCharacterFocus(cast stage.sprite, stage.id, type);
    var charData:Null<StageDataCharacter> = AssetEditorStageHandler.getStageCharacterData((cast stage.sprite : Stage)._data, type);
    var position:Null<Array<Float>> = charData?.position;
    if (focus == null || position == null) return null;
    return FlxPoint.get(focus.x - position[0], focus.y - position[1]);
  }

  /**
   * Follow the character the game camera is attached to, if any.
   */
  function followGameCameraCharacter():Void
  {
    var type:Null<CharacterType> = gameCameraFocusType;
    var focus:Null<FlxPoint> = gameCameraFocus;
    if (type == null || focus == null || gameCameraDragOffset != null) return;

    var relative:Null<FlxPoint> = getGameCameraRelativeFocus(type);
    if (relative == null) return;
    var last:Null<FlxPoint> = gameCameraFocusRelative;
    if (last != null)
    {
      focus.add(relative.x - last.x, relative.y - last.y);
      last.put();
    }
    gameCameraFocusRelative = relative;
  }

  /**
   * Drag the game camera. It snaps to the characters' focus points unless Alt is held.
   */
  function updateGameCameraDrag():Void
  {
    var offset:Null<FlxPoint> = gameCameraDragOffset;
    if (offset != null && (!gameCameraShown || !FlxG.mouse.pressed))
    {
      var target:Null<FlxPoint> = gameCameraSnapHint;
      if (target != null && gameCameraShown)
      {
        setGameCameraFocus(target.x, target.y);
        attachGameCamera(gameCameraSnapHintType);
        this.playSound(AssetEditorFeedbackHandler.SOUND_SNAP);
      }
      clearGameCameraSnapHint();
      offset.put();
      gameCameraDragOffset = null;
      Screen.instance.setCursor('default');
      return;
    }
    clearGameCameraSnapHint();
    if (!gameCameraShown) return;

    var mouse:FlxPoint = FlxG.mouse.getWorldPosition(camView);
    if (offset == null)
    {
      if (FlxG.mouse.justPressed && !isCursorOverHaxeUI && this.isCursorInViewport() && placingCharacterId == null && !isModalDialogOpen
        && !this.isClickingThroughGameCamera() && isOverGameCamera(mouse.x, mouse.y))
      {
        var focus:FlxPoint = getGameCameraFocus(FlxPoint.get());
        gameCameraDragOffset = FlxPoint.get(focus.x - mouse.x, focus.y - mouse.y);
        focus.put();
        attachGameCamera(null);
        Screen.instance.setCursor('grabbing');
      }
      mouse.put();
      return;
    }

    var x:Float = Math.round(mouse.x + offset.x);
    var y:Float = Math.round(mouse.y + offset.y);
    mouse.put();

    // Find the focus point to snap to, unless Alt is held.
    var stage:Null<AssetEditorObject> = this.getLoadedStage();
    if (stage != null && !FlxG.keys.pressed.ALT)
    {
      var zoom:Float = camView.zoom > 0 ? camView.zoom : 1.0;
      var nearestDistance:Float = GAME_CAMERA_SNAP_DISTANCE / zoom;
      for (type in [DAD, GF, BF])
      {
        var target:Null<FlxPoint> = this.getCharacterFocus(cast stage.sprite, stage.id, type);
        if (target == null) continue;
        var distance:Float = Math.sqrt(Math.pow(target.x - x, 2) + Math.pow(target.y - y, 2));
        if (distance > nearestDistance) continue;
        nearestDistance = distance;
        gameCameraSnapHint = target;
        gameCameraSnapHintType = type;
      }
    }

    setGameCameraFocus(x, y);
  }

  function setGameCameraFocus(x:Float, y:Float):Void
  {
    var focus:Null<FlxPoint> = gameCameraFocus;
    if (focus == null) gameCameraFocus = FlxPoint.get(x, y);
    else
      focus.set(x, y);
  }

  function clearGameCameraSnapHint():Void
  {
    gameCameraSnapHint = null;
    gameCameraSnapHintType = null;
  }

  static function getCharacterTypeName(type:CharacterType):String
  {
    return switch (type)
    {
      case DAD: 'Opponent';
      case GF: 'Girlfriend';
      default: 'Player';
    };
  }

  /**
   * Whether a point in the world is inside the game camera's outline.
   */
  function isOverGameCamera(worldX:Float, worldY:Float):Bool
  {
    var focus:FlxPoint = getGameCameraFocus(FlxPoint.get());
    var zoom:Float = this.getStageCameraZoom();
    var over:Bool = Math.abs(worldX - focus.x) <= gameplayWidth / zoom / 2 && Math.abs(worldY - focus.y) <= gameplayHeight / zoom / 2;
    focus.put();
    return over;
  }

  /**
   * Outline what the game's camera sees.
   */
  function updateGameCameraPreview():Void
  {
    for (line in gameCameraPreviewLines) line.visible = gameCameraShown;
    var hintType:Null<CharacterType> = gameCameraShown && gameCameraSnapHint != null ? gameCameraSnapHintType : null;
    updateGameCameraHints(hintType);

    gameCameraSnapLabel.visible = hintType != null;
    if (hintType != null)
    {
      var text:String = 'Snapping to ${getCharacterTypeName(hintType)}';
      if (gameCameraSnapLabel.text != text) gameCameraSnapLabel.text = text;
      gameCameraSnapLabel.color = GAME_CAMERA_HINT_COLORS[GAME_CAMERA_HINT_TYPES.indexOf(hintType)];
      gameCameraSnapLabel.setPosition(FlxG.mouse.gameX + GAME_CAMERA_SNAP_LABEL_OFFSET, FlxG.mouse.gameY + GAME_CAMERA_SNAP_LABEL_OFFSET);
    }
    var dimTarget:Float = gameCameraShown && gameCameraDragOffset != null ? GAME_CAMERA_DIM_ALPHA : 0;
    var dimStep:Float = GAME_CAMERA_DIM_ALPHA * FlxG.elapsed / GAME_CAMERA_DIM_FADE_TIME;
    gameCameraDimAlpha = gameCameraDimAlpha < dimTarget ? Math.min(dimTarget, gameCameraDimAlpha + dimStep) : Math.max(dimTarget,
      gameCameraDimAlpha - dimStep);
    var dimmed:Bool = gameCameraShown && gameCameraDimAlpha > 0;
    for (dim in gameCameraDimSprites)
    {
      dim.visible = dimmed;
      dim.alpha = gameCameraDimAlpha;
    }
    if (!gameCameraShown) return;

    var focus:FlxPoint = getGameCameraFocus(FlxPoint.get());
    placeGameCameraOutline(gameCameraPreviewLines, focus.x, focus.y);
    if (dimmed) placeGameCameraDim(focus.x, focus.y);
    focus.put();
  }

  /**
   * Outline each character's camera position.
   * @param snapType The character the camera will snap to.
   */
  function updateGameCameraHints(snapType:Null<CharacterType>):Void
  {
    var stage:Null<AssetEditorObject> = gameCameraShown ? this.getLoadedStage() : null;
    for (i => type in GAME_CAMERA_HINT_TYPES)
    {
      var lines:Array<FlxSprite> = gameCameraHintLines[i];
      var target:Null<FlxPoint> = stage != null ? this.getCharacterFocus(cast stage.sprite, stage.id, type) : null;
      for (line in lines)
      {
        line.visible = target != null;
        line.alpha = type == snapType ? 1 : GAME_CAMERA_HINT_ALPHA;
      }
      if (target != null) placeGameCameraOutline(lines, target.x, target.y);
    }
  }

  /**
   * Cover everything outside what the game's camera sees from a point.
   */
  function placeGameCameraDim(centerX:Float, centerY:Float):Void
  {
    var zoom:Float = this.getStageCameraZoom();
    var width:Float = gameplayWidth / zoom;
    var height:Float = gameplayHeight / zoom;
    var left:Float = centerX - width / 2;
    var top:Float = centerY - height / 2;
    var reach:Float = GAME_CAMERA_DIM_REACH;

    var rects:Array<Array<Float>> = [
      [left - reach, top - reach, width + reach * 2, reach],
      [left - reach, top + height, width + reach * 2, reach],
      [left - reach, top, reach, height],
      [left + width, top, reach, height]
    ];
    for (i => dim in gameCameraDimSprites)
    {
      var rect:Array<Float> = rects[i];
      dim.setPosition(rect[0], rect[1]);
      dim.scale.set(rect[2], rect[3]);
      dim.updateHitbox();
    }
  }

  /**
   * Put an outline around what the game's camera sees from a point.
   */
  function placeGameCameraOutline(lines:Array<FlxSprite>, centerX:Float, centerY:Float):Void
  {
    var zoom:Float = this.getStageCameraZoom();
    var width:Float = gameplayWidth / zoom;
    var height:Float = gameplayHeight / zoom;
    var left:Float = centerX - width / 2;
    var top:Float = centerY - height / 2;
    // The same thickness on screen at any zoom.
    var t:Float = GAME_CAMERA_PREVIEW_THICKNESS / camView.zoom;

    var rects:Array<Array<Float>> = [
      [left - t, top - t, width + t * 2, t],
      [left - t, top + height, width + t * 2, t],
      [left - t, top, t, height],
      [left + width, top, t, height]
    ];
    for (i => line in lines)
    {
      var rect:Array<Float> = rects[i];
      line.setPosition(rect[0], rect[1]);
      line.scale.set(rect[2], rect[3]);
      line.updateHitbox();
    }
  }

  function updateCheckerboardResolution():Void
  {
    var zoom:Float = camView.zoom;
    if (zoom <= 0) return;

    var cellPixels:Int = Std.int(Math.max(1, Math.round(CHECKERBOARD_CELL_SIZE * zoom)));
    if (cellPixels == checkerboardCellPixels) return;
    checkerboardCellPixels = cellPixels;

    // An even number of cells, to tile the pattern.
    var cellsPerTile:Int = Std.int(Math.max(2, Math.floor(CHECKERBOARD_TILE_SIZE / cellPixels / 2) * 2));
    var tilePixels:Int = cellPixels * cellsPerTile;

    var oldGraphic:Null<FlxGraphic> = checkerboard.graphic;
    var dark:Bool = theme == ChartEditorTheme.Dark;
    checkerboard.loadGraphic(buildCheckerboardTile(cellPixels, tilePixels, dark ? CHECKERBOARD_DARK_COLOR_A : CHECKERBOARD_COLOR_A,
      dark ? CHECKERBOARD_DARK_COLOR_B : CHECKERBOARD_COLOR_B));
    if (oldGraphic != null) FlxG.bitmap.remove(oldGraphic);

    var textureScale:Float = CHECKERBOARD_CELL_SIZE / cellPixels;
    checkerboard.scale.set(textureScale, textureScale);
    checkerboard.origin.set(0, 0);
  }

  /**
   * Make a checkerboard texture.
   * Draws one block of four cells, then doubles it until the tile is full.
   */
  static function buildCheckerboardTile(cellPixels:Int, tilePixels:Int, colorA:Int, colorB:Int):BitmapData
  {
    var tile:BitmapData = new BitmapData(tilePixels, tilePixels, false, colorA);
    var rect:Rectangle = new Rectangle(cellPixels, 0, cellPixels, cellPixels);
    tile.fillRect(rect, colorB);
    rect.setTo(0, cellPixels, cellPixels, cellPixels);
    tile.fillRect(rect, colorB);

    var point:Point = new Point();
    var block:Int = cellPixels * 2;
    var filled:Int = block;
    while (filled < tilePixels)
    {
      rect.setTo(0, 0, Math.min(filled, tilePixels - filled), block);
      point.setTo(filled, 0);
      tile.copyPixels(tile, rect, point);
      filled *= 2;
    }
    filled = block;
    while (filled < tilePixels)
    {
      rect.setTo(0, 0, tilePixels, Math.min(filled, tilePixels - filled));
      point.setTo(0, filled);
      tile.copyPixels(tile, rect, point);
      filled *= 2;
    }
    return tile;
  }

  override public function update(elapsed:Float):Void
  {
    if (criticalFailure) return;

    if (uiScaleDirty && !FlxG.mouse.pressed)
    {
      uiScaleDirty = false;
      ChartEditorScaleMode.apply(uiScale * UI_SCALE_FACTOR);
    }

    // Leave room for the debug display.
    menubar.paddingLeft = funkin.Preferences.debugDisplay == DebugDisplayMode.Off ? null : 256.0;

    if (mainView != null && (FlxG.mouse.deltaWheel.x != 0 || FlxG.mouse.deltaWheel.y != 0) && !isCursorOverHaxeUI) mainView.handleTrackpadScroll();

    textInputWasFocused = isTextInputFocused;
    super.update(elapsed);

    // Shift + mouse wheel moves the Build tab selection forward or back a layer.
    if (FlxG.keys.pressed.SHIFT && !isCursorOverHaxeUI)
    {
      var wheel:Float = FlxG.mouse.deltaWheel.y != 0 ? FlxG.mouse.deltaWheel.y : FlxG.mouse.deltaWheel.x;
      if (wheel != 0) this.getPropertiesToolbox()?.nudgeBuildZIndex(wheel > 0 ? 1 : -1);
    }

    this.pinToolboxes();
    HaxeUITextHistory.update();
    hideStuckToolTip();
    this.updateUndoRedoMenuItems();

    _cameraTarget.x = FlxMath.lerp(_cameraTarget.x, goToPoint.x, 0.8);
    _cameraTarget.y = FlxMath.lerp(_cameraTarget.y, goToPoint.y, 0.8);

    camView.scroll.copyFrom(_cameraTarget);
    camView.scroll.x += (gameplayWidth - camView.width) / 2;
    camView.scroll.y += (gameplayHeight - camView.height) / 2;

    updateGameCamera();
    this.updateLoadedStage(elapsed);
    updateGameCameraPreview();

    updateCheckerboardResolution();

    this.updateDoubleClick();

    this.updateClickSounds();
    updateGameCameraDrag();

    var propertiesToolbox:Null<AssetEditorPropertiesToolbox> = this.getPropertiesToolbox();
    propertiesToolbox?.handleOffsetDrag();

    this.updateSelection();
    this.updateSelectionDither();
    this.updateCharacterPlacement();

    propertiesToolbox?.handleAnimationKeybinds();
    propertiesToolbox?.handleBuildKeybinds();

    this.updateAnimationPreview();
    this.updateOnionSkin();
    this.updateLoadingThrobber(elapsed);

    this.updateViewportCursor();
    this.endFrame();
  }

  /**
   * Hide stuck tooltips.
   * I hate HaxeUI
   */
  @:access(haxe.ui.tooltips.ToolTipManager)
  function hideStuckToolTip():Void
  {
    var manager:ToolTipManager = ToolTipManager.instance;
    if (manager._currentRegion != null) return;

    var target:Null<Component> = manager._currentComponent;
    var shown:Bool = manager._toolTip != null && !manager._toolTip.hidden;
    if (target == null && !shown) return;

    var mouseX:Null<Float> = Screen.instance.currentMouseX;
    var mouseY:Null<Float> = Screen.instance.currentMouseY;
    if (target != null && isComponentShown(target) && mouseX != null && mouseY != null && target.hitTest(mouseX, mouseY)) return;

    manager.stopCurrent();
    manager.hideCurrentToolTip();
  }

  /**
   * Whether a component and everything it's in is shown.
   */
  static function isComponentShown(component:Component):Bool
  {
    var current:Null<Component> = component;
    var root:Null<Component> = null;
    while (current != null)
    {
      if (current.hidden) return false;
      root = current;
      current = current.parentComponent;
    }
    return root != null && Screen.instance.rootComponents.contains(root);
  }

  static inline function ctrlOrCmd(input:String):String
  {
    return PlatformUtil.isMacOS() ? '⌘+$input' : 'Ctrl+$input';
  }

  override public function draw():Void
  {
    if (criticalFailure) return;

    gameView.showTarget();
    applyParallax();
    super.draw();
    restoreParallax();
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (criticalFailure || camHUD == null) return;
    camView.setSize(FlxG.width, FlxG.height);
    camHUD.setSize(FlxG.width, FlxG.height);
    if (root != null)
    {
      root.width = Screen.instance.width;
      root.height = Screen.instance.height;
    }
    welcomeDialog?.fitToScreen();
    var dialogs:Array<Null<Dialog>> = [welcomeDialog, userGuideDialog, newCharacterDialog, newNoteStyleDialog, newStageDialog, preferencesDialog];
    for (dialog in dialogs)
    {
      if (dialog != null) dialog.centerDialogComponent(dialog);
    }
    preferencesDialog?.refreshUIScaleLabel();
  }

  override function onPreHotReload():Void
  {
    performCleanup();
  }

  override function startOutro(onComplete:() -> Void):Void
  {
    FocusManager.instance.focus = null;
    @:privateAccess FocusManager.instance._lastFocuses.clear();
    super.startOutro(onComplete);
  }

  override public function destroy():Void
  {
    polymod.hscript._internal.Interp.nullSafeAccess = false;
    performCleanup();
    super.destroy();
  }

  function performCleanup():Void
  {
    if (criticalFailure) return;
    criticalFailure = true;

    funkin.play.GameOverSubState.reset();
    funkin.play.PauseSubState.reset();
    funkin.play.Countdown.reset();
    
    Screen.instance.unregisterEvent(KeyboardEvent.KEY_DOWN, onScreenKeyDown);

    this.cleanupAutoSave();
    this.cancelPlacement(false);
    this.destroyOnionSkin();
    restoreScrollFactors();
    this.clearHistory();
    this.clearSelectionDither();
    this.disposeAllStages();
    this.disposeExternalPropGraphics();
    this.disposeLoadingThrobber();
    AssetEditorPixelHitHandler.clearMasks();
    for (object in removedObjects) object.sprite.destroy();
    removedObjects = [];
    this.destroyAllToolboxes();
    var dialogs:Array<Null<Dialog>> = [userGuideDialog, newCharacterDialog, newNoteStyleDialog, newPropDialog, newStageDialog, welcomeDialog, preferencesDialog];
    for (dialog in dialogs) dialog?.disposeComponent();
    userGuideDialog = null;
    newCharacterDialog = null;
    newNoteStyleDialog = null;
    newPropDialog = null;
    newStageDialog = null;
    welcomeDialog = null;
    preferencesDialog = null;
    @:privateAccess FocusManager.instance._lastFocuses.clear();
    this.restoreCharacterData();

    WindowUtil.setWindowTitle('Friday Night Funkin\'');
    FlxG.autoPause = funkin.Preferences.autoPause;

    Cursor.hide();
    FlxG?.sound?.music?.stop();

    restoreScaleMode();
  }

  function restoreScaleMode():Void
  {
    FlxG.signals.preStateSwitch.remove(restoreScaleMode);
    ChartEditorScaleMode.restore();
  }

  function onScreenKeyDown(event:KeyboardEvent):Void
  {
    if (isTextInputFocused)
    {
      // Undo typing in the text field before the editor's history.
      if (event.ctrlKey && !event.altKey && !isModalDialogOpen)
      {
        if (event.keyCode == FlxKey.Z && !event.shiftKey)
        {
          if (!HaxeUITextHistory.undo()) this.undoLastCommand();
        }
        else if (event.keyCode == FlxKey.Y || (event.keyCode == FlxKey.Z && event.shiftKey))
        {
          if (!HaxeUITextHistory.redo()) this.redoLastCommand();
        }
      }
      return;
    }
    if (textInputWasFocused) return;

    switch ([event.keyCode, event.ctrlKey, event.altKey, event.shiftKey])
    {
      // File menu
      case [FlxKey.Q, true, false, false]:
        onMenubarExit(null);
      case [FlxKey.S, true, false, false]:
        this.saveSelection(false);
      case [FlxKey.S, true, false, true]:
        this.saveSelection(true);

      // Edit menu
      case [FlxKey.Z, true, false, false] if (!isModalDialogOpen):
        this.undoLastCommand();
      case [FlxKey.Y, true, false, false] | [FlxKey.Z, true, false, true] if (!isModalDialogOpen):
        this.redoLastCommand();

      // View menu
      case [FlxKey.R, true, false, false]:
        onResetCameraScroll(null);
      case [FlxKey.G, true, false, false]:
        onResetCameraZoom(null);

      // Help menu
      case [FlxKey.F1, false, false, false]:
        onUserGuide(null);
      case [FlxKey.N, true, false, false] if (!isModalDialogOpen):
        openWelcomeDialog();

      // Escape stops placing, or deselects.
      case [FlxKey.ESCAPE, false, false, false]:
        if (placingCharacterId != null) this.cancelPlacement();
        else
          this.setSelection([]);
      case [FlxKey.DELETE, false, false, false] | [FlxKey.BACKSPACE, false, false, false]:
        this.deleteSelection();

      default:
    }
  }

  /**
   * Draw every sprite with a scroll factor of 1, or put their real scroll factors back.
   */
  function setIgnoreScrollFactors(value:Bool):Void
  {
    if (value == ignoreScrollFactors) return;
    ignoreScrollFactors = value;
    if (menubarItemIgnoreScrollFactors.selected != value) menubarItemIgnoreScrollFactors.selected = value;

    if (!value)
    {
      restoreScrollFactors();
      return;
    }
    for (object in placedObjects.concat(removedObjects)) overrideScrollFactors(object.sprite);
  }

  function restoreScrollFactors():Void
  {
    ignoreScrollFactors = false;
    for (sprite => scrollFactor in originalScrollFactors)
    {
      sprite.scrollFactor?.copyFrom(scrollFactor);
      scrollFactor.put();
    }
    originalScrollFactors.clear();
  }

  /**
   * Set the scroll factor of a sprite, and every sprite in it, to 1.
   */
  function overrideScrollFactors(sprite:FlxSprite):Void
  {
    if (Std.isOfType(sprite, FlxTypedSpriteGroup))
    {
      var group:FlxTypedSpriteGroup<FlxSprite> = cast sprite;
      for (member in group.members)
      {
        if (member != null) overrideScrollFactors(member);
      }
      return;
    }

    if (!originalScrollFactors.exists(sprite)) originalScrollFactors.set(sprite, FlxPoint.get().copyFrom(sprite.scrollFactor));
    sprite.scrollFactor.set(1, 1);
  }

  /**
   * Add a placed object to the editor.
   * @param zIndex The layer to put it on. Defaults to the top.
   */
  public function addObject(object:AssetEditorObject, ?zIndex:Int):Void
  {
    object.removed = false;
    removedObjects.remove(object);
    placedObjects.push(object);

    if (object.parentStage != null)
    {
      this.addToStage(object);
      if (ignoreScrollFactors) overrideScrollFactors(object.sprite);
      return;
    }

    object.zIndex = zIndex ?? nextObjectZIndex;
    if (object.zIndex >= nextObjectZIndex) nextObjectZIndex = object.zIndex + 1;
    object.sprite.cameras = [camGame];
    if (ignoreScrollFactors) overrideScrollFactors(object.sprite);
    objectLayer.add(object.sprite);
    object.layerCompanions();
    for (companion in object.companions) objectLayer.add(companion);
    objectLayer.sort(SortUtil.byZIndex, FlxSort.ASCENDING);
    if (object.category == STAGE) this.applyStageCameraFilters();
  }

  /**
   * Take a placed object out of the editor. It's kept in `removedObjects` for undo.
   */
  public function removeObject(object:AssetEditorObject):Void
  {
    placedObjects.remove(object);
    if (object.parentStage != null) this.removeFromStage(object);
    else
    {
      objectLayer.remove(object.sprite, true);
      for (companion in object.companions) objectLayer.remove(companion, true);
    }
    object.removed = true;
    if (!removedObjects.contains(object)) removedObjects.push(object);
    if (object.category == STAGE) this.applyStageCameraFilters();
  }

  @:bind(menubarItemSave, MouseEvent.CLICK)
  function onMenubarSave(_)
  {
    this.saveSelection(false);
  }

  @:bind(menubarItemOpenBackups, MouseEvent.CLICK)
  function onMenubarOpenBackups(_)
  {
    this.openBackupsFolder();
  }

  @:bind(menubarItemSaveAs, MouseEvent.CLICK)
  function onMenubarSaveAs(_)
  {
    this.saveSelection(true);
  }

  @:bind(menubarItemSaveAsFolder, MouseEvent.CLICK)
  function onMenubarSaveAsFolder(_)
  {
    this.saveSelection(true, true);
  }

  /**
   * Set whether the theme music plays, and save it.
   */
  public function setThemeMusicEnabled(enabled:Bool):Void
  {
    Save.instance.chartEditorThemeMusic.value = enabled;
    var music:Null<FlxSound> = FlxG.sound.music;
    if (music == null) return;
    if (enabled) music.fadeIn(2, music.volume, 1);
    else
      music.fadeOut(0.5, 0);
  }

  /**
   * Show the welcome dialog.
   */
  function openWelcomeDialog():Void
  {
    if (welcomeDialog != null || criticalFailure) return;

    welcomeDialog = new AssetEditorWelcomeDialog(this);
    welcomeDialog.showDialog();
    welcomeDialog.onDialogClosed = (_) -> welcomeDialog = null;
  }

  /**
   * Load a stage from the stage registry.
   */
  public function loadStage(stageId:String):Void
  {
    this.requestStage(stageId);
  }

  /**
   * Open the dialog for adding a prop to the loaded stage.
   */
  public function openNewPropDialog():Void
  {
    if (newPropDialog != null || this.getLoadedStage() == null) return;

    this.cancelPlacement();
    newPropDialog = new AssetEditorNewPropDialog(this);
    newPropDialog.showDialog();
    newPropDialog.onDialogClosed = (_) -> newPropDialog = null;
  }

  @:bind(menubarItemOpenCharacter, MouseEvent.CLICK)
  function onOpenCharacter(_)
  {
    this.cancelPlacement();
    this.openCharacterFile();
  }

  @:bind(menubarItemOpenStage, MouseEvent.CLICK)
  function onOpenStage(_)
  {
    this.openStageFile();
  }

  @:bind(menubarItemNewStage, MouseEvent.CLICK)
  function onNewStage(_)
  {
    if (newStageDialog != null) return;

    this.cancelPlacement();
    newStageDialog = new AssetEditorNewStageDialog(this);
    newStageDialog.showDialog();
    newStageDialog.onDialogClosed = (_) -> newStageDialog = null;
  }

  @:bind(menubarItemNewCharacter, MouseEvent.CLICK)
  function onNewCharacter(_)
  {
    if (newCharacterDialog != null) return;

    this.cancelPlacement();
    newCharacterDialog = new AssetEditorNewCharacterDialog(this);
    newCharacterDialog.showDialog();
    newCharacterDialog.onDialogClosed = (_) -> newCharacterDialog = null;
  }

  /**
   * Open the dialog for creating a Note Style.
   * The ID is checked against both registry entries and styles created in this session.
   */
  @:bind(menubarItemNewNoteStyle, MouseEvent.CLICK)
  public function onNewNoteStyle(_):Void
  {
    if (newNoteStyleDialog != null || criticalFailure) return;

    this.cancelPlacement();
    newNoteStyleDialog = new AssetEditorNewNoteStyleDialog(
      this,
      id -> createdNoteStyles.exists(id) || NoteStyleRegistry.instance.listEntryIds().contains(id),
      (name, author, fallback) -> AssetEditorNoteStyleDataHandler.makeNoteStyleData(name, author, fallback)
    );
    newNoteStyleDialog.showDialog();
    newNoteStyleDialog.onDialogClosed = (_) -> newNoteStyleDialog = null;
  }

  /**
   * Create the initial data for a new Note Style.
   */
  public function makeNoteStyleData(name:String, author:String, fallback:Null<String>):funkin.data.notestyle.NoteStyleData
  {
    return AssetEditorNoteStyleDataHandler.makeNoteStyleData(name, author, fallback);
  }

  /**
   * Browse for a Note Style archive or standalone Note Style JSON file.
   */
  @:bind(menubarItemOpenNoteStyle, MouseEvent.CLICK)
  public function openNoteStyleFile(_):Void
  {
    if (criticalFailure) return;

    this.cancelPlacement();
    FileUtil.browseForFile('Open Note Style', [FileUtil.FILE_FILTER_FNFN, FileUtil.FILE_FILTER_JSON], function(file)
    {
      var path:Null<String> = file.fullPath;
      if (path != null) this.openFile(Path.normalize(path));
    });
  }

  /**
   * Add a character made with New Character, and start placing it.
   */
  public function onCharacterCreated(charId:String, data:CharacterData, texture:AssetEditorCharacterTexture, ?extraTextures:Array<AssetEditorCharacterTexture>):Void
  {
    this.performCommand(new CreateCharacterCommand(charId, data, texture, extraTextures));
    this.beginCharacterPlacement(charId);
  }

  function onMenuBeforeClose(event:UIEvent):Void
  {
    if (InputUtil.pressedControlOrCommand()) event.cancel();
  }

  @:bind(menubarItemPreferences, MouseEvent.CLICK)
  function onMenubarPreferences(_)
  {
    if (preferencesDialog != null) return;

    preferencesDialog = new AssetEditorPreferencesDialog(this);
    preferencesDialog.showDialog(false);
    preferencesDialog.onDialogClosed = (_) -> preferencesDialog = null;
  }

  /**
   * Change the theme and save it.
   */
  public function setTheme(value:ChartEditorTheme):Void
  {
    if (value == theme) return;
    theme = value;
    Save.instance.chartEditorTheme.value = value;

    checkerboardCellPixels = 0;
    updateCheckerboardResolution();
  }

  @:bind(menubarItemUndo, MouseEvent.CLICK)
  function onMenubarUndo(_)
  {
    this.undoLastCommand();
  }

  @:bind(menubarItemRedo, MouseEvent.CLICK)
  function onMenubarRedo(_)
  {
    this.redoLastCommand();
  }

  @:bind(menubarItemDelete, MouseEvent.CLICK)
  function onMenubarDelete(_)
  {
    this.deleteSelection();
  }

  @:bind(menubarItemWelcomeDialog, MouseEvent.CLICK)
  function onWelcomeDialog(_)
  {
    openWelcomeDialog();
  }

  @:bind(menubarItemUserGuide, MouseEvent.CLICK)
  function onUserGuide(_)
  {
    if (userGuideDialog != null) return;

    userGuideDialog = new AssetEditorUserGuideDialog();
    userGuideDialog.showDialog();
    userGuideDialog.onDialogClosed = (_) -> userGuideDialog = null;
  }

  @:bind(menubarItemExit, MouseEvent.CLICK)
  function onMenubarExit(_)
  {
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(None, None)
    });
  }

  @:bind(menubarItemResetCameraScroll, MouseEvent.CLICK)
  function onResetCameraScroll(_)
  {
    var stage:Null<AssetEditorObject> = this.getLoadedStage();
    if (stage != null)
    {
      fitViewToStage(stage, false, true, false);
      return;
    }

    var offset:FlxPoint = computeViewportCenterOffset();
    goToPoint.copyFrom(offset);
    offset.put();
  }

  @:bind(menubarItemResetCameraZoom, MouseEvent.CLICK)
  function onResetCameraZoom(_)
  {
    var stage:Null<AssetEditorObject> = this.getLoadedStage();
    if (stage != null)
    {
      fitViewToStage(stage, true, false, false);
      return;
    }

    pivotZoomOnViewport(() -> camView.zoom = 1.0);
  }

  /**
   * Zoom and scroll to show what the game's camera sees of the stage's characters, or the whole stage if it has none.
   */
  public function fitViewToStage(stageObject:AssetEditorObject, zoomToFit:Bool = true, scrollToFit:Bool = true, snap:Bool = true):Void
  {
    var stage:Stage = cast stageObject.sprite;
    var stageZoom:Float = this.getStageCameraZoom();
    var viewWidth:Float = gameplayWidth / stageZoom;
    var viewHeight:Float = gameplayHeight / stageZoom;

    var cameraArea:Null<FlxRect> = null;
    for (type in [DAD, GF, BF])
    {
      var focus:Null<FlxPoint> = this.getCharacterFocus(stage, stageObject.id, type);
      if (focus == null) continue;
      var view:FlxRect = FlxRect.get(focus.x - viewWidth / 2, focus.y - viewHeight / 2, viewWidth, viewHeight);
      if (cameraArea == null) cameraArea = view;
      else
      {
        cameraArea.union(view);
        view.put();
      }
    }

    if (cameraArea != null) cameraArea.set(cameraArea.x - cameraArea.width * STAGE_FIT_REACH, cameraArea.y - cameraArea.height * STAGE_FIT_REACH,
      cameraArea.width * (1 + STAGE_FIT_REACH * 2), cameraArea.height * (1 + STAGE_FIT_REACH * 2));
    fitViewToBounds(getWorldBounds(stage, null, cameraArea), zoomToFit, scrollToFit, snap);
    cameraArea?.put();
  }

  /**
   * Zoom and scroll to fit an area of the world between the toolboxes.
   * @param bounds The area, which is put back in its pool.
   * @param zoomToFit Whether to zoom to fit it.
   * @param scrollToFit Whether to center it between the toolboxes.
   * @param snap Whether to jump there instead of gliding.
   */
  function fitViewToBounds(bounds:Null<FlxRect>, zoomToFit:Bool = true, scrollToFit:Bool = true, snap:Bool = true):Void
  {
    if (bounds == null) return;

    // The part of the screen the toolboxes don't cover.
    var left:Float = 0;
    var right:Float = FlxG.width;
    var objectsToolbox:Null<Dialog> = activeToolboxes.get(ASSET_EDITOR_TOOLBOX_OBJECTS);
    if (objectsToolbox != null && !objectsToolbox.hidden) left = objectsToolbox.left + objectsToolbox.width;
    var propertiesToolbox:Null<Dialog> = activeToolboxes.get(ASSET_EDITOR_TOOLBOX_PROPERTIES);
    if (propertiesToolbox != null && !propertiesToolbox.hidden) right = propertiesToolbox.left;
    var top:Float = menubar.height ?? 0;
    var bottom:Float = FlxG.height;

    if (bounds.width > 0 && bounds.height > 0 && right > left && bottom > top)
    {
      var fitZoom:Float = FlxMath.bound(Math.min((right - left) / bounds.width, (bottom - top) / bounds.height) * VIEW_FIT_MARGIN, MIN_ZOOM, MAX_ZOOM);
      if (zoomToFit && !scrollToFit) pivotZoomOnViewport(() -> camView.zoom = fitZoom);
      else
      {
        if (zoomToFit) camView.zoom = fitZoom;
        var zoom:Float = camView.zoom;

        // Put the object's middle in the middle of the gap.
        var centerX:Float = bounds.x + bounds.width / 2;
        var centerY:Float = bounds.y + bounds.height / 2;
        goToPoint.set(centerX - gameplayWidth / 2 - ((left + right) / 2 - FlxG.width / 2) / zoom,
          centerY - gameplayHeight / 2 - ((top + bottom) / 2 - FlxG.height / 2) / zoom);
      }
      if (snap) _cameraTarget.copyFrom(goToPoint);
    }
    bounds.put();
  }

  /**
   * The area of the world a sprite covers, or `null` if nothing in it is shown.
   */
  static function getWorldBounds(sprite:FlxSprite, result:Null<FlxRect>, ?within:FlxRect):Null<FlxRect>
  {
    if (!sprite.exists || !sprite.visible) return result;

    var members:Null<Array<FlxSprite>> = getGroupMembers(sprite);
    if (members != null)
    {
      for (member in members)
      {
        if (member != null) result = getWorldBounds(member, result, within);
      }
      return result;
    }

    // Sprites that don't reach into the area are left out.
    if (within != null
      && (sprite.x + sprite.width <= within.x || sprite.x >= within.right || sprite.y + sprite.height <= within.y || sprite.y >= within.bottom)) return result;

    if (result == null) return FlxRect.get(sprite.x, sprite.y, sprite.width, sprite.height);
    var right:Float = Math.max(result.right, sprite.x + sprite.width);
    var bottom:Float = Math.max(result.bottom, sprite.y + sprite.height);
    result.x = Math.min(result.x, sprite.x);
    result.y = Math.min(result.y, sprite.y);
    result.width = right - result.x;
    result.height = bottom - result.y;
    return result;
  }

  /**
   * How far the middle of the viewport is from the middle of the screen, in world units.
   */
  function computeViewportCenterOffset():FlxPoint
  {
    if (mainView == null || mainView.width <= 0 || mainView.height <= 0) return FlxPoint.get(0, 0);

    var dx:Float = FlxG.width / 2 - (mainView.screenLeft + mainView.width / 2);
    var dy:Float = FlxG.height / 2 - (mainView.screenTop + mainView.height / 2);
    var zoom:Float = camView.zoom > 0 ? camView.zoom : 1.0;
    return FlxPoint.get(dx / zoom, dy / zoom);
  }

  /**
   * Change the zoom, keeping the middle of the viewport where it is.
   */
  function pivotZoomOnViewport(mutateZoom:Void->Void):Void
  {
    var oldOffset:FlxPoint = computeViewportCenterOffset();
    mutateZoom();
    var newOffset:FlxPoint = computeViewportCenterOffset();
    goToPoint.add(newOffset.x - oldOffset.x, newOffset.y - oldOffset.y);
    oldOffset.put();
    newOffset.put();
  }

  function onViewportZoom(e:CameraViewportEvent):Void
  {
    var scale:Float = FlxMath.bound(Math.exp(e.zoomDelta / 10.0), 0.75, 1.25);
    pivotZoomOnViewport(() -> camView.zoom = FlxMath.bound(camView.zoom * scale, MIN_ZOOM, MAX_ZOOM));
  }

  function onViewportPanStart(_:CameraViewportEvent):Void
  {
    viewportPanBlocked = gameCameraDragOffset != null;
    if (viewportPanBlocked) return;
    viewportPanning = true;
    MouseUtil.mouseCamDrag(goToPoint, true, true);
  }

  function onViewportPan(_:CameraViewportEvent):Void
  {
    if (viewportPanBlocked) return;
    MouseUtil.mouseCamDrag(goToPoint, false, true);
  }

  function onViewportPanEnd(_:CameraViewportEvent):Void
  {
    viewportPanBlocked = false;
    viewportPanning = false;
    // Set the editor's cursor again after the viewport changed it.
    viewportCursorDirty = true;
  }

  function onViewportGesturePan(e:CameraViewportEvent):Void
  {
    var zoom:Float = camView.zoom > 0 ? camView.zoom : 1.0;
    goToPoint.subtract(e.panDeltaX / zoom, e.panDeltaY / zoom);
  }
}

/**
 * What to open the Asset Editor with.
 */
typedef AssetEditorParams =
{
  /**
   * A `.fnfs` or `.fnfchar` to open on start.
   */
  var ?openPath:String;
}
#end
