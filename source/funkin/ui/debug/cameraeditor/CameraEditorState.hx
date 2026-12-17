package funkin.ui.debug.cameraeditor;

#if FEATURE_CAMERA_EDITOR
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.input.keyboard.FlxKey;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.assets.FunkinAssetCache;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.assets.FunkinAssetCache;
import funkin.data.character.CharacterRegistry;
import funkin.data.event.SongEventRegistry;
import funkin.data.song.SongData.SongCharacterData;
import funkin.data.song.SongData.SongChartData;
import funkin.data.song.SongData.SongEventData;
import flixel.util.FlxSort;
import funkin.data.song.SongData.SongEventDataRaw;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongDataUtils;
import funkin.data.song.importer.ChartManifestData;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinAnimationController;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.input.Cursor;
import funkin.modding.events.ScriptEvent.SongEventScriptEvent;
import funkin.modding.events.ScriptEvent.CustomEventScriptEvent;
import funkin.play.event.CustomSongEvent;
import funkin.play.event.CustomSongEvent.CustomEventRunner;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.modding.events.ScriptEventType;
import funkin.play.PlayState;
import funkin.util.SortUtil;
import funkin.play.character.BaseCharacter;
import funkin.play.event.SongEvent;
import funkin.play.notes.NoteSprite;
import funkin.play.stage.Stage;
import funkin.save.Save;
import funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode;
import funkin.ui.debug.cameraeditor.commands.AddEventCommand;
import funkin.ui.debug.cameraeditor.commands.AddLayerCommand;
import funkin.ui.debug.cameraeditor.commands.AutoSortLayersCommand.AutoSortPlan;
import funkin.ui.debug.cameraeditor.commands.AutoSortLayersCommand;
import funkin.ui.debug.cameraeditor.commands.CameraEditorCommand;
import funkin.ui.debug.cameraeditor.commands.CompoundCommand;
import funkin.ui.debug.cameraeditor.commands.FlattenLayerCommand;
import funkin.ui.debug.cameraeditor.commands.MoveLayerCommand;
import funkin.ui.debug.cameraeditor.commands.MoveResizeEventCommand;
import funkin.ui.debug.cameraeditor.commands.PasteEventsCommand;
import funkin.ui.debug.cameraeditor.commands.RemoveEventCommand;
import funkin.ui.debug.cameraeditor.commands.RemoveLayerCommand;
import funkin.ui.debug.cameraeditor.commands.RenameLayerCommand;
import funkin.ui.debug.cameraeditor.data.ChartDocument;
import funkin.ui.debug.cameraeditor.components.AboutDialog;
import funkin.ui.debug.cameraeditor.components.AutoGenDialog;
import funkin.ui.debug.cameraeditor.components.AutoSortLayersConfirmDialog;
import funkin.ui.debug.cameraeditor.components.AutoSortLayersConfirmDialog.AutoSortPreview;
import funkin.ui.debug.cameraeditor.components.AutoSortLayersConfirmDialog.AutoSortPreviewRow;
import funkin.ui.debug.cameraeditor.components.BackupAvailableDialog;
import funkin.ui.debug.cameraeditor.components.DeleteLayerConfirmDialog;
import funkin.ui.debug.cameraeditor.components.PreferencesDialog;
import funkin.ui.debug.cameraeditor.components.UploadChartDialog;
import funkin.ui.debug.cameraeditor.components.UserGuideDialog;
import funkin.ui.debug.cameraeditor.components.VirtualCameraRectangle;
import funkin.ui.debug.cameraeditor.components.WelcomeDialog;
import funkin.ui.debug.cameraeditor.handlers.CameraEditorCommandHandler;
import funkin.ui.debug.cameraeditor.handlers.CameraEditorImportExportHandler;
import funkin.ui.debug.cameraeditor.handlers.CameraEditorNotificationHandler;
import funkin.ui.debug.charting.ChartEditorState;
import funkin.ui.debug.charting.handlers.chart.ChartEditorImportExportHandler;
import funkin.ui.debug.charting.util.ChartEditorScaleMode;
import funkin.ui.haxeui.components.editors.camera.CameraViewportEvent;
import funkin.ui.haxeui.components.editors.timeline.TimelineEvent;
import funkin.ui.haxeui.components.editors.timeline.TimelineLayerData;
import funkin.ui.haxeui.components.editors.timeline.TimelineUtil;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.ui.transition.preload.hotreload.HotReloadState.HotReloadStateParams;
import funkin.util.FileUtil;
import funkin.util.InputUtil;
import funkin.util.MouseUtil;
import funkin.util.SortUtil;
import funkin.util.WindowUtil;
import funkin.util.assets.SoundUtil;
import funkin.util.file.FNFCUtil.FNFCData;
import funkin.util.logging.CrashHandler;
import funkin.util.macro.ConsoleMacro;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.ui.backend.flixel.MouseHelper;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.containers.Panel;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.containers.menus.MenuOptionBox;
import haxe.ui.containers.windows.WindowManager;
import haxe.ui.core.Screen;
import haxe.ui.events.KeyboardEvent;
import haxe.ui.events.MouseEvent;
import haxe.ui.events.UIEvent;
import haxe.ui.Toolkit;
import haxe.ui.focus.FocusManager;
import haxe.ui.notifications.NotificationManager;
import haxe.ui.notifications.NotificationType;

using StringTools;

/**
 * The EYES OF GOD......
 */
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/camera-editor/main-view.xml'))
class CameraEditorState extends UIState implements ConsoleClass
{
  /**
   * CONSTANTS
   */
  // ==============================

  /**
   * The path to save backups to, when the editor is closed unexpectedly.
   */
  public static final BACKUPS_PATH:String = './backups/charts/';

  /**
   * The current instance of the Camera Editor.
   */
  public static var instance:CameraEditorState = null;

  static inline var CAMERA_REPLAY_DEBOUNCE:Float = 0.2;

  /**
   * The time threshold at which seeking backwards in the timeline requires
   * a full recalculation of song state based on chart events.
   */
  public static final SEEK_TOLERANCE_MS:Float = 100;

  /**
   * INSTANCE DATA
   */
  // ==============================

  /**
   * The chart data document. Holds metadata, variations, audio bytes, manifest,
   * working file path, and the dirty flag — everything that gets read from or
   * written to the on-disk `.fnfc`. UI side-effects (window title, autosave
   * timer, recent-files menu) listen on document signals.
   */
  public var chart:ChartDocument;

  public var currentVariation(get, set):String;

  inline function get_currentVariation():String return chart.currentVariation;

  inline function set_currentVariation(value:String):String return chart.currentVariation = value;

  /**
   * The song chart data for all this chart's variations.
   */
  public var songDatas(get, set):Map<String, SongChartData>;

  inline function get_songDatas():Map<String, SongChartData> return chart.songDatas;

  inline function set_songDatas(value:Map<String, SongChartData>):Map<String, SongChartData> return chart.songDatas = value;

  /**
   * The song metadata for all this chart's variations.
   */
  public var songMetadatas(get, set):Map<String, SongMetadata>;

  inline function get_songMetadatas():Map<String, SongMetadata> return chart.songMetadatas;

  inline function set_songMetadatas(value:Map<String, SongMetadata>):Map<String, SongMetadata> return chart.songMetadatas = value;

  /**
   * The song metadata for the currently selected variation.
   */
  public var currentSongMetadata(get, never):Null<SongMetadata>;

  inline function get_currentSongMetadata():Null<SongMetadata> return chart.currentSongMetadata;

  /**
   * The song chart data for the currently selected variation.
   */
  public var currentSongChartData(get, never):Null<SongChartData>;

  inline function get_currentSongChartData():Null<SongChartData> return chart.currentSongChartData;

  /**
   * The currently playing instrumental track for this chart.
   */
  public var currentInstrumental:Null<FunkinSound> = null;

  /**
   * The currently playing vocal tracks for this chart.
   */
  public var currentVocals:Array<FunkinSound> = [];

  /**
   * The vocal tracks of `currentVocals` that belong to the player.
   */
  var playerVocals:Array<FunkinSound> = [];

  // Preferences, shared with the Chart Editor.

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

  /**
   * Whether the theme music plays while no song is loaded.
   */
  public var playThemeMusic(default, set):Bool = true;

  function set_playThemeMusic(value:Bool):Bool
  {
    playThemeMusic = value;
    if (FlxG.sound.music != null && FlxG.sound.music.playing && FlxG.sound.music != currentInstrumental)
    {
      FlxG.sound.music.fadeTween?.cancel();
      if (value) FlxG.sound.music.fadeIn(1, FlxG.sound.music.volume, 1);
      else
        FlxG.sound.music.volume = 0;
    }
    return value;
  }

  public var instrumentalVolume:Float = 1.0;
  public var playerVocalVolume:Float = 1.0;
  public var opponentVocalVolume:Float = 1.0;

  public static var gameplayWidth:Float = 1280;
  public static var gameplayHeight:Float = 720;

  var preferencesDialog:Null<PreferencesDialog> = null;

  /**
   * The game size the dialogs were last placed for.
   */
  var dialogLayoutSize:FlxPoint = new FlxPoint();

  /**
   * The currently selected difficulty.
   */
  public var currentDifficulty(get, set):String;

  inline function get_currentDifficulty():String return chart.currentDifficulty;

  inline function set_currentDifficulty(value:String):String return chart.currentDifficulty = value;

  /**
   * The note data for the currently selected difficulty.
   */
  public var currentNotes(get, never):Array<SongNoteData>;

  inline function get_currentNotes():Array<SongNoteData> return chart.currentNotes;

  /**
   * The sprite which visualizes the camera rectangle during song previews.
   */
  public var cameraRect:VirtualCameraRectangle = new VirtualCameraRectangle(0, 0);

  public var vCamDebug:FunkinSprite = null;

  var cachedEventIndex = 0;
  var cachedNoteIndex = 0;

  public var replayPosition:Float = -1;

  var replayBfAnimTime:Null<Float> = null;
  var replayDadAnimTime:Null<Float> = null;
  var replayBfAnimWindowEnd:Float = -1;
  var replayDadAnimWindowEnd:Float = -1;

  public function invalidateCameraReplay():Void
  {
    replayPosition = -1;
  }

  /**
   * Whether a full camera replay is waiting to run.
   */
  var cameraReplayPending:Bool = false;

  /**
   * Seconds left before the waiting replay runs.
   */
  var cameraReplayDelay:Float = 0;

  public function requestCameraReplay():Void
  {
    cameraReplayPending = true;
    cameraReplayDelay = CAMERA_REPLAY_DEBOUNCE;
  }

  function trackPlayAnimationEvent(eventData:SongEventData):Void
  {
    var targetName:Null<String> = eventData.getString('target');
    if (targetName == null) targetName = 'boyfriend';

    var eventBeatTime:Float = conductorInUse.getTimeInSteps(eventData.time) / Constants.STEPS_PER_BEAT;
    var nextBeatIndex:Int = Math.floor(eventBeatTime) + 1;
    var nextBeatTimeMs:Float = conductorInUse.getBeatTimeInMs(nextBeatIndex);
    if (nextBeatTimeMs <= eventData.time)
    {
      nextBeatIndex += 1;
      nextBeatTimeMs = conductorInUse.getBeatTimeInMs(nextBeatIndex);
    }

    switch (targetName)
    {
      case 'boyfriend' | 'bf' | 'player':
        replayBfAnimTime = eventData.time;
        replayBfAnimWindowEnd = nextBeatTimeMs;
      case 'dad' | 'opponent':
        replayDadAnimTime = eventData.time;
        replayDadAnimWindowEnd = nextBeatTimeMs;
      default:
    }
  }

  /**
   * The current stage being displayed in the background.
   */
  public var currentStage:Null<Stage> = null;

  /**
   * The instrumental track data for all this chart's variations.
   */
  public var audioInstTrackData(get, set):Map<String, Bytes>;

  inline function get_audioInstTrackData():Map<String, Bytes> return chart.audioInstTrackData;

  inline function set_audioInstTrackData(value:Map<String, Bytes>):Map<String, Bytes> return chart.audioInstTrackData = value;

  /**
   * The vocal track data for all this chart's variations.
   */
  public var audioVocalTrackData(get, set):Map<String, Bytes>;

  inline function get_audioVocalTrackData():Map<String, Bytes> return chart.audioVocalTrackData;

  inline function set_audioVocalTrackData(value:Map<String, Bytes>):Map<String, Bytes> return chart.audioVocalTrackData = value;

  /**
   * The song manifest data for this chart, used for parsing data from the FNFC file.
   * If none already exists, it's initialized with the current song name in lower-kebab-case.
   */
  public var songManifestData(get, set):ChartManifestData;

  inline function get_songManifestData():ChartManifestData return chart.songManifestData;

  inline function set_songManifestData(value:ChartManifestData):ChartManifestData return chart.songManifestData = value;

  /**
   * The list of events currently selected in the timeline.
   */
  public var selectedSongEvents(default, set):Array<SongEventData> = [];

  var hasClipboardEvent:Bool = false;

  function set_selectedSongEvents(value:Array<SongEventData>):Array<SongEventData>
  {
    selectedSongEvents = value ?? [];
    this.loadSelectedSongEvent();
    if (timeline != null && timeline.viewport != null) timeline.viewport.setSelectedEvents(selectedSongEvents);
    return selectedSongEvents;
  }

  /**
   * The event currently selected in the timeline.
   * If multiple are selected, returns the first event.
   */
  public var selectedSongEvent(get, set):Null<SongEventData>;

  inline function get_selectedSongEvent():Null<SongEventData> return selectedSongEvents.length == 1 ? selectedSongEvents[0] : null;

  function set_selectedSongEvent(value:Null<SongEventData>):Null<SongEventData>
  {
    selectedSongEvents = value == null ? [] : [value];
    return value;
  }

  var hasSelection(get, never):Bool;

  inline function get_hasSelection():Bool return selectedSongEvents.length > 0;

  /**
   * A list of previous working file paths.
   * Also known as the "recent files" list.
   * The first element is [null] if the current working file has not been saved anywhere yet.
   */
  public var previousWorkingFilePaths(get, set):Array<Null<String>>;

  inline function get_previousWorkingFilePaths():Array<Null<String>> return chart.previousWorkingFilePaths;

  inline function set_previousWorkingFilePaths(value:Array<Null<String>>):Array<Null<String>> return chart.previousWorkingFilePaths = value;

  /**
   * The current file path which the camera editor is working with.
   * If `null`, the current chart has not been saved yet.
   */
  public var currentWorkingFilePath(get, set):Null<String>;

  inline function get_currentWorkingFilePath():Null<String> return chart.currentWorkingFilePath;

  inline function set_currentWorkingFilePath(value:Null<String>):Null<String> return chart.currentWorkingFilePath = value;

  /**
   * Whether the current chart being worked on has been modified since it was last saved.
   */
  public var saved(get, set):Bool;

  inline function get_saved():Bool return chart.saved;

  inline function set_saved(value:Bool):Bool return chart.saved = value;

  function onChartSavedChanged():Void
  {
    updateWindowTitle();

    if (!chart.saved)
    {
      if (autoSaveTimer == null) autoSaveTimer = new FlxTimer();
      if (!autoSaveTimer.finished) autoSaveTimer.cancel();
      autoSaveTimer.start(Constants.AUTOSAVE_TIMER_DELAY_SEC, (_:FlxTimer) -> {
        #if FEATURE_MULTITHREADING
        funkin.util.tasks.TaskHandler.performSimpleTask(() -> {
          saveBackup();
          return true;
        });
        #else
        saveBackup();
        #end
      });
    }
  }

  function onChartWorkingFileChanged():Void
  {
    populateOpenRecentMenu();
    updateWindowTitle();
    applyCanQuickSave();
  }

  function onChartRecentsChanged():Void
  {
    updateWindowTitle();
    populateOpenRecentMenu();
    applyCanQuickSave();
  }

  /**
   * The path to the current file being operated on.
   */
  public var currentFile(default, set):String = '';

  function set_currentFile(value:String):String
  {
    currentFile = value;

    updateWindowTitle();

    // TODO: Update list of recent files to include this file.

    return value;
  }

  @:bind(menubarItemRelativeView.selected)
  var isCameraRelative(default, set):Bool = false;
  var relativeZoom:Float = 1.0;

  function set_isCameraRelative(val:Bool):Bool
  {
    isCameraRelative = val;
    onResetCameraScroll(null);

    return val;
  }

  /**
   * Whether the camera preview should display extended widescreen bounds.
   */
  @:bind(menubarItemExtendedBounds.selected)
  public var showCameraExtendedBounds(default, set):Bool = false;

  function set_showCameraExtendedBounds(val:Bool):Bool
  {
    showCameraExtendedBounds = val;
    cameraRect.showExtendedBounds = val;
    return val;
  }

  /**
   * Whether the camera preview should display passepartout.
   */
  @:bind(menubarItemPassepartout.selected)
  public var showCameraPassepartout(default, set):Bool = false;

  function set_showCameraPassepartout(val:Bool):Bool
  {
    showCameraPassepartout = val;
    cameraRect.showPassepartout = val;
    menubarSliderPassepartoutTransparency.disabled = !val;
    return val;
  }

  /**
   * Whether the camera preview should display camera bopping.
   */
  @:bind(menubarItemDoBopping.selected)
  public var doBopping(default, set):Bool = false;

  function set_doBopping(val:Bool):Bool
  {
    doBopping = val;
    cameraRect.doBopping = val;
    return val;
  }

  /**
   * Whether the timeline shows the chart's sub-beats and snaps to them.
   */
  @:bind(menubarItemShowSubBeats.selected)
  public var showSubBeats(default, set):Bool = true;

  function set_showSubBeats(val:Bool):Bool
  {
    showSubBeats = val;
    if (timeline != null) timeline.viewport.showSubBeats = val;
    return val;
  }

  /**
   * Whether the timeline zooms around the playhead rather than the cursor. Remembered between sessions.
   */
  public var zoomToPlayhead(default, set):Bool = false;

  function set_zoomToPlayhead(val:Bool):Bool
  {
    zoomToPlayhead = val;
    if (timeline != null && timeline.viewport != null) timeline.viewport.zoomToPlayhead = val;
    if (Save.instance.cameraEditorZoomToPlayhead.value != val) Save.instance.cameraEditorZoomToPlayhead.value = val;
    return val;
  }

  /**
   * Whether the cameras are fitted above the timeline, showing exactly what the gameplay camera would. Remembered between sessions.
   */
  public var fitCameraToViewport(default, set):Bool = false;

  function set_fitCameraToViewport(val:Bool):Bool
  {
    var changed:Bool = val != fitCameraToViewport;
    fitCameraToViewport = val;
    if (Save.instance.cameraEditorFitCameraToViewport.value != val) Save.instance.cameraEditorFitCameraToViewport.value = val;
    if (changed && camRelative != null)
    {
      applyCameraViewportScale();
      onResetCameraScroll(null);
    }
    return val;
  }

  /**
   * Whether the camera preview should display song events.
   */
  public var doSongEvents(default, set):Bool = true;

  function set_doSongEvents(val:Bool):Bool
  {
    doSongEvents = val;
    replayCameraTimeline(conductorInUse.songPosition, true);
    return val;
  }

  /**
   * The opacity of the camera preview's passepartout.
   */
  @:bind(menubarSliderPassepartoutTransparency.pos)
  public var cameraPassepartoutTransparency(default, set):Float = 50;

  function set_cameraPassepartoutTransparency(val:Float):Float
  {
    cameraPassepartoutTransparency = val;
    cameraRect.passepartoutTransparency = val / 100;
    return val;
  }

  /**
   * Whether the user is focused on an input in the Haxe UI, and inputs are being fed into it.
   * If the user clicks off the input, focus will leave.
   */
  var isHaxeUIFocused(get, never):Bool;

  function get_isHaxeUIFocused():Bool
  {
    return funkin.util.HaxeUIFocusUtil.isFocused();
  }

  /**
   * Whether the user's mouse cursor is hovering over a SOLID component of the HaxeUI.
   * If so, we can ignore certain mouse events underneath.
   */
  var isCursorOverHaxeUI(get, never):Bool;

  function get_isCursorOverHaxeUI():Bool
  {
    return Screen.instance.hasSolidComponentUnderPoint(Screen.instance.currentMouseX, Screen.instance.currentMouseY);
  }

  /**
   * The value of `isCursorOverHaxeUI` from the previous frame.
   * This is useful because we may have just clicked a menu item, causing the menu to disappear.
   */
  var wasCursorOverHaxeUI:Bool = false;

  /**
   * The camera that the HUD is rendered to.
   */
  var camHUD:FlxCamera;

  /**
   * The camera that the game underneath the HUD is rendered to.
   */
  var camGame:FlxCamera;

  var camRelative:FlxCamera;

  /**
   * The default zoom level of the stage's camera, used for calculating relative zoom levels for events like ZoomCamera. Updated whenever a new stage is built.
   */
  var defaultStageZoom:Float = 1.0;

  /**
   * HAXEUI COMPONENTS
   */
  // ==============================

  /**
   * The About dialog, opened from the menu bar.
   */
  public var aboutDialog:AboutDialog;

  /**
   * The dialog which warns the user that they are about to leave the editor without saving.
   */
  public var exitConfirmDialog:Dialog;

  var userGuideDialog:UserGuideDialog;
  var deleteLayerConfirmDialog:Dialog;
  var autoSortLayersDialog:Dialog;

  /**
   * The Welcome dialog (new chart / open recent / load template).
   * Tracked so we don't open it twice.
   */
  var welcomeDialog:WelcomeDialog;

  /**
   * The properties panel on the right side.
   * Holds the properties container, which gets swapped when a different event type is selected.
   */
  var propertiesPanel:Panel;

  // Auto-save

  /**
   * A timer used to auto-save the chart after a period of inactivity.
   */
  var autoSaveTimer:Null<FlxTimer> = null;

  /*
   * Toasty for notifications.
   */
  var toastText:Null<FlxText> = null;

  /**
   * The tween that fades out the toast text.
   */
  var toastTween:Null<FlxTween> = null;

  /**
   * Whether an edit sound already played this frame.
   */
  var editSoundPlayed:Bool = false;

  /**
   * Plays an editing sound, at most once per frame.
   * @param path The sound path, as passed to `Paths.sound`.
   */
  public function playEditSound(path:String):Void
  {
    if (editSoundPlayed) return;
    editSoundPlayed = true;
    FunkinSound.playSoundOnce(Paths.sound(path));
  }

  // History

  /**
   * The list of command previously performed. Used for undoing previous actions.
   */
  var undoHistory:Array<CameraEditorCommand> = [];

  /**
   * The list of commands that have been undone. Used for redoing previous actions.
   */
  var redoHistory:Array<CameraEditorCommand> = [];

  /**
   * Whether the undo/redo histories have changed since the last time the UI was updated.
   */
  var commandHistoryDirty(default, set):Bool = true;

  function set_commandHistoryDirty(value:Bool):Bool
  {
    commandHistoryDirty = value;

    if (value)
    {
      updateUndoRedoMenuItems();
      commandHistoryDirty = false;
    }

    return commandHistoryDirty;
  }

  /**
   * If true, we are currently in the process of quitting the camera editor.
   * Skip any update functions as most of them will call a crash.
   */
  var criticalFailure:Bool = false;

  var songEvents:Array<SongEventData> = [];
  var addEventMenu:AddEventMenu;
  var shouldShowBackupAvailableDialog(get, set):Bool;

  function get_shouldShowBackupAvailableDialog():Bool
  {
    return Save.instance.cameraEditorHasBackup.value && CameraEditorImportExportHandler.getLatestBackupPath() != null;
  }

  function set_shouldShowBackupAvailableDialog(value:Bool):Bool
  {
    return Save.instance.cameraEditorHasBackup.value = value;
  }

  /**
   * LIFE CYCLE FUNCTIONS
   */
  // ==============================

  /**
   * The params which were passed in when the Camera Editor was initialized.
   */
  var params:Null<CameraEditorParams>;

  public function new(?params:CameraEditorParams)
  {
    super();
    this.params = params;
    this.chart = new ChartDocument();
  }

  override public function create():Void
  {
    polymod.hscript._internal.Interp.nullSafeAccess = true;

    vCamDebug = new FunkinSprite(0, 0);
    vCamDebug.makeGraphic(32, 32, FlxColor.RED);
    vCamDebug.origin.set(16, 16);

    WindowManager.instance.reset();
    instance = this;
    TimelineUtil.clearSchemaCache();

    chart.savedChanged.add(onChartSavedChanged);
    chart.workingFileChanged.add(onChartWorkingFileChanged);
    chart.recentsChanged.add(onChartRecentsChanged);

    FlxG.sound.music?.stop();
    WindowUtil.setWindowTitle("Friday Night Funkin\' Camera Editor");

    loadPreferences();

    gameplayWidth = FlxG.width;
    gameplayHeight = FlxG.height;
    ChartEditorScaleMode.apply(uiScale);
    uiScaleDirty = false;
    dialogLayoutSize.set(FlxG.width, FlxG.height);
    FlxG.signals.preStateSwitch.add(restoreScaleMode);

    // NOTE: Always use `FunkinCamera` instead of `FlxCamera` when manually instantiating cameras.
    // This allows the blend mode shader used on some devices to work properly.
    camGame = new FunkinCamera();
    camGame.bgColor.alpha = 0;
    camRelative = new FunkinCamera();
    camHUD = new FunkinCamera();
    camHUD.bgColor.alpha = 0;

    FlxG.cameras.reset(camRelative); // Cam relative is default
    FlxG.cameras.add(camGame, false);
    FlxG.cameras.add(camHUD, false);
    FlxG.cameras.setDefaultDrawTarget(camRelative, true);

    persistentUpdate = false;

    super.create();
    root.scrollFactor.set();
    root.cameras = [camHUD];
    root.width = FlxG.width;
    root.height = FlxG.height;

    menubar.height = 35;

    haxe.ui.Toolkit.callLater(applySavedUIPreferences);

    WindowManager.instance.container = root;
    Screen.instance.addComponent(root);

    this.setupNotifications();
    applyCanQuickSave();

    WindowUtil.windowExit.add(windowClose);
    CrashHandler.errorSignal.add(autosavePerCrash);
    CrashHandler.criticalErrorSignal.add(autosavePerCrash);

    Cursor.show();
    FunkinSound.playMusicTrack(Paths.music('ui/editors/chart-editor/artistic-expression'), {
      volume: 0.0
    });
    if (playThemeMusic) FlxG.sound.music.fadeIn(10, 0, 1);

    populateLoadVariationMenu();
    populateOpenRecentMenu();

    menubarItemDoSongEvents.selected = true;
    menubarItemDoSongEvents.onChange = _ -> if (doSongEvents != menubarItemDoSongEvents.selected) doSongEvents = menubarItemDoSongEvents.selected;

    zoomToPlayhead = Save.instance.cameraEditorZoomToPlayhead.value;
    timeline.viewport.zoomToPlayhead = zoomToPlayhead;
    fitCameraToViewport = Save.instance.cameraEditorFitCameraToViewport.value;

    registerTimelineEvents();

    addEventMenu = new AddEventMenu(function(eventData)
    {
      var selectedLayer = timeline.viewport.layers[timeline.viewport.selectedLayerIndex];
      var raw:SongEventDataRaw = eventData;
      raw.editorLayer = selectedLayer.name == "Default" ? null : selectedLayer.name;
      raw.time = timeline.snapMs(raw.time);

      var cmd = new AddEventCommand(eventData);
      this.performCommand(cmd);
      selectedSongEvent = eventData;
    });

    add(cameraRect);
    cameraRect.cameras = [camGame];

    toastText = new FlxText(0, 0, 0, '', 16);
    toastText.setBorderStyle(OUTLINE, FlxColor.BLACK, 1);
    toastText.scrollFactor.set();
    toastText.cameras = [camHUD];
    toastText.alpha = 0;
    toastText.zIndex = 100000;
    add(toastText);
    // add(vCamDebug);
    vCamDebug.zIndex = cameraRect.zIndex + 1;

    mainView.registerEvent(CameraViewportEvent.ZOOM, onViewportZoom);
    mainView.registerEvent(CameraViewportEvent.PAN_START, onViewportPanStart);
    mainView.registerEvent(CameraViewportEvent.PAN, onViewportPan);
    mainView.registerEvent(CameraViewportEvent.GESTURE_PAN, onViewportGesturePan);

    CameraEditorPropertiesPanelHandler.initialize();
    this.initializePropertiesPanel();

    Screen.instance.registerEvent(KeyboardEvent.KEY_DOWN, onScreenKeyDown);

    // TODO: Reuse ChartEditorShortcutHandler.applyPlatformShortcutText() when more shortcuts are added.
    #if mac
    menubarItemUndo.shortcutText = '⌘+Z';
    menubarItemRedo.shortcutText = '⌘+Y';
    #end

    if (params != null && params.loadFromPath != null)
    {
      try
      {
        // Camera editor was opened from the command line. Open the FNFC file now!
        this.loadSongFromFNFCPath(params.loadFromPath);
        if (params.targetSongVariation != null) switchVariation(params.targetSongVariation);
        if (params.targetSongDifficulty != null) currentDifficulty = params.targetSongDifficulty;
        if (params.targetSongPosition != null) setTimePosition(params.targetSongPosition);
      }
      catch (e)
      {
        this.failure('Failed to Load Chart', '$e');
        // Song failed to load, open the Welcome dialog so we aren't in a broken state.
        var welcomeDialog = this.openWelcomeDialog();
        if (shouldShowBackupAvailableDialog)
        {
          openBackupAvailableDialog(welcomeDialog);
        }
      }
    }
    else if (params != null && params.loadFromTemplate != null)
    {
      var targetSongId = params.loadFromTemplate;
      var targetSongDifficulty = params.targetSongDifficulty ?? null;
      var targetSongVariation = params.targetSongVariation ?? null;

      try
      {
        this.loadSongFromTemplate(targetSongId, targetSongDifficulty, targetSongVariation);
      }
      catch (e)
      {
        this.failure('Failed to Load Song', '$e');
        // Song failed to load, open the Welcome dialog so we aren't in a broken state.
        var welcomeDialog = this.openWelcomeDialog();
        if (shouldShowBackupAvailableDialog)
        {
          openBackupAvailableDialog(welcomeDialog);
        }
        return;
      }
    }
    else if (params != null && params.loadFromFNFCData != null)
    {
      try
      {
        this.loadSongFromFNFCData(params.loadFromFNFCData);
        if (params.targetSongVariation != null) switchVariation(params.targetSongVariation);
        if (params.targetSongDifficulty != null) currentDifficulty = params.targetSongDifficulty;
        if (params.targetSongPosition != null) setTimePosition(params.targetSongPosition);
      }
      catch (e)
      {
        this.failure('Failed to Load Song', '$e');
        // Song failed to load, open the Welcome dialog so we aren't in a broken state.
        var welcomeDialog = this.openWelcomeDialog();
        if (shouldShowBackupAvailableDialog)
        {
          openBackupAvailableDialog(welcomeDialog);
        }
        return;
      }
    }
    else
    {
      var welcomeDialog = this.openWelcomeDialog();
      if (shouldShowBackupAvailableDialog)
      {
        openBackupAvailableDialog(welcomeDialog);
      }
    }

    Toolkit.callLater(() ->
    {
      @:nullSafety(Off)
      {
        final f = FocusManager.instance.focus;
        if (f != null) f.focus = false;
      }
      for (root in haxe.ui.core.Screen.instance.rootComponents)
      {
        root.removeClass(":hover", false, true);
        root.removeClass(":down", false, true);
      }
    });
  }

  override function onPreHotReload():Void
  {
    performCleanup();
  }

  override function getHotReloadParams():HotReloadStateParams
  {
    return {
      targetState: () -> new CameraEditorState({
        loadFromPath: currentWorkingFilePath,
        loadFromFNFCData: (
          currentWorkingFilePath == null
          && chart.songMetadatas.size() > 0
        ) ? CameraEditorImportExportHandler.buildFNFCDataFromCurrentChart(this) : null, // We want to reload the FNFCData so the user doesn't lose progress.
        targetSongDifficulty: this.currentDifficulty,
        targetSongVariation: this.currentVariation,
        targetSongPosition: Conductor.instance.songPosition
      })
    }
  }

  var goToPoint:FlxPoint = new FlxPoint();
  var previousTime:Float = 0;
  var completedEvents:Array<SongEventData> = [];

  // Maybe in the future we can handle the special tankman picospeaker/otisspeaker events?

  public function handlePlayAnimationEvent(data:SongEventData):Void
  {
    if (currentStage == null) return;

    var targetName:Null<String> = data.getString('target');
    if (targetName == null) targetName = 'boyfriend';

    var anim = data.getString('anim');
    if (anim == null) anim = 'idle';

    var force = data.getBool('force');
    if (force == null) force = false;

    var target:FlxSprite = null;

    switch (targetName)
    {
      case 'boyfriend' | 'bf' | 'player':
        target = currentStage.getBoyfriend();
      case 'dad' | 'opponent':
        target = currentStage.getDad();
      case 'girlfriend' | 'gf':
        target = currentStage.getGirlfriend();
      default:
        target = currentStage.getNamedProp(targetName);
        if (target == null)
        {
          trace('Unknown animation target: $targetName');
        }
        else
        {
          trace('Fetched animation target $targetName from stage.');
        }
    }

    if (target != null)
    {
      if (target.animation == null)
      {
        trace('Target $targetName does not have an animation controller.');
        return;
      }

      if (target.animation.name == anim && target.animation.finished) return;

      if (Std.isOfType(target, BaseCharacter))
      {
        var targetChar:BaseCharacter = cast target;
        targetChar.playAnimation(anim, force, force);
      }
      else
      {
        target.animation.play(anim, force);
      }
    }
    else
    {
      trace('Unknown PlayAnimation target: $targetName');
    }
  }

  /**
   * Update the camera preview's bop settings based on the data for a `SetCameraBop` chart event.
   *
   * @param data The event data to use.
   * @param preserveCurrentState
   */
  public function handleSetCameraBopEvent(data:SongEventData,
    preserveCurrentState:Bool = false):Void
  {
    var rate:Float = data.getFloat('rate') ?? Constants.DEFAULT_ZOOM_RATE;
    var offset:Float = data.getFloat('offset') ?? Constants.DEFAULT_ZOOM_OFFSET;
    var intensity:Float = data.getFloat('intensity') ?? 1.0;

    cameraRect.setCameraBop(rate, offset, intensity, preserveCurrentState);
  }

  /**
   * Process song events for the current chart.
   * This never removes them as we need to maybe reprocess events depending on the time of the song.
   * EX: Reversing the song time should re-trigger events that were already triggered.
   */
  public function processEvents():Void
  {
    if (songEvents == null || songEvents.length == 0) return;
    for (i in cachedEventIndex...songEvents.length)
    {
      var eventData = songEvents[i];
      if (eventData == null) continue;

      if (completedEvents.contains(eventData)) continue;
      var activationTime = eventData.getActivationTime(conductorInUse);
      if (eventData == null || activationTime > conductorInUse.songPosition || activationTime < previousTime) continue;

      var eventEvent:SongEventScriptEvent = new SongEventScriptEvent(eventData);

      var doDispatch:Bool = true;

      switch (eventData.eventKind)
      {
        case 'FocusCamera':
          cameraRect.handleFocusCamera(eventData);
        case 'ZoomCamera':
          cameraRect.handleZoomCamera(defaultStageZoom, eventData);
        case 'SetCameraBop':
          handleSetCameraBopEvent(eventData);
        case 'PlayAnimation':
          handlePlayAnimationEvent(eventData);
          trackPlayAnimationEvent(eventData);
        default:
          doDispatch = false;
          if (doSongEvents)
          {
            dispatchScriptSongEvent(eventData);
            if (eventData.eventKind == CustomSongEvent.KIND) customEvents.start(eventData, conductorInUse);
          }
      }

      if (doDispatch)
      {
        dispatchEvent(eventEvent);
      }

      eventEvent.finish();
    }

    advanceEventIndex(conductorInUse.songPosition);

    customEvents.update(conductorInUse.songPosition, dispatchCustomEvent);

    previousTime = conductorInUse.songPosition;
    if (replayPosition >= 0) replayPosition = conductorInUse.songPosition;
  }

  function advanceEventIndex(position:Float):Void
  {
    while (cachedEventIndex < songEvents.length)
    {
      var next:Null<SongEventData> = songEvents[cachedEventIndex];
      if (next != null && next.getActivationTime(conductorInUse) > position) break;
      cachedEventIndex++;
    }
  }

  function dispatchScriptSongEvent(eventData:SongEventData):Void
  {
    dispatchToStageScripts(new SongEventScriptEvent(eventData));
  }

  var customEvents:CustomEventRunner = new CustomEventRunner();

  function dispatchReplayedCustomEvent(event:CustomEventScriptEvent):Void
  {
    dispatchCustomEvent(event);
  }

  var eventAnimations:Array<
    {sprite:FlxSprite, anim:flixel.animation.FlxAnimation, startMs:Float, finished:Bool}> = [];
  var stageSpritesCache:Null<Array<FlxSprite>> = null;

  function stageSprites():Array<FlxSprite>
  {
    if (stageSpritesCache != null) return stageSpritesCache;
    var result:Array<FlxSprite> = [];
    if (currentStage == null) return result;
    function collect(group:flixel.group.FlxGroup.FlxTypedGroup<Dynamic>):Void
    {
      for (member in group.members)
      {
        if (member == null || !member.exists) continue;
        if (Std.isOfType(member, FlxSprite))
        {
          var sprite:FlxSprite = cast member;
          if (sprite.animation != null) result.push(sprite);
        }
        if (Std.isOfType(member, flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup))
        {
          var spriteGroup:flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup<Dynamic> = cast member;
          collect(cast spriteGroup.group);
        }
        else if (Std.isOfType(member, flixel.group.FlxGroup.FlxTypedGroup)) collect(cast member);
      }
    }
    collect(currentStage.group);
    return result;
  }

  function dispatchCustomEvent(event:CustomEventScriptEvent):Void
  {
    var sprites:Array<FlxSprite> = stageSprites();
    var before:Array<Null<flixel.animation.FlxAnimation>> = [for (sprite in sprites) sprite.animation.curAnim];
    var beforeFrames:Array<Int> = [for (sprite in sprites) sprite.animation.curAnim?.curFrame ?? -1];
    var beforeFinished:Array<Bool> = [for (sprite in sprites) sprite.animation.curAnim?.finished ?? true];

    dispatchToStageScripts(event);

    for (i in 0...sprites.length)
    {
      var sprite:FlxSprite = sprites[i];
      var anim:Null<flixel.animation.FlxAnimation> = sprite.animation.curAnim;
      if (anim == null) continue;
      var started:Bool = anim != before[i] || (anim.curFrame == 0 && beforeFrames[i] != 0) || (beforeFinished[i] && !anim.finished);
      if (!started) continue;

      eventAnimations = eventAnimations.filter(entry -> entry.sprite != sprite);
      var startMs:Float = event.eventData.getActivationTime(conductorInUse);
      var entry = {
        sprite: sprite,
        anim: anim,
        startMs: startMs,
        finished: false
      };
      eventAnimations.push(entry);
      if (event.isReplay) seekEventAnimation(entry, startMs + event.elapsedMs);
    }
  }

  function seekEventAnimations(position:Float):Void
  {
    eventAnimations = eventAnimations.filter(entry -> entry.sprite.exists && entry.sprite.animation?.curAnim == entry.anim);
    for (entry in eventAnimations.copy()) seekEventAnimation(entry, position);
  }

  function seekEventAnimation(entry:
    {sprite:FlxSprite, anim:flixel.animation.FlxAnimation, startMs:Float, finished:Bool}, position:Float):Void
  {
    var anim:flixel.animation.FlxAnimation = entry.anim;
    if (anim.numFrames <= 0) return;
    var frame:Int = Std.int(Math.max(0, position - entry.startMs) / 1000 * anim.frameRate);
    if (!anim.looped && frame >= anim.numFrames)
    {
      anim.finish();
      if (!entry.finished)
      {
        entry.finished = true;
        entry.sprite.animation.onFinish.dispatch(anim.name);
      }
      return;
    }
    entry.finished = false;
    anim.curFrame = anim.looped ? frame % anim.numFrames : frame;
  }

  var pausedEventSprites:Array<FlxSprite> = [];

  function syncCustomEventPause(playing:Bool):Void
  {
    if (playing)
    {
      if (pausedEventSprites.length == 0) return;
      for (sprite in pausedEventSprites)
      {
        var anim:Null<flixel.animation.FlxAnimation> = sprite.animation?.curAnim;
        if (anim != null) anim.paused = false;
      }
      pausedEventSprites = [];
      return;
    }

    for (sprite in[for (entry in eventAnimations) entry.sprite])
    {
      var anim:Null<flixel.animation.FlxAnimation> = sprite.animation.curAnim;
      if (anim == null || anim.paused || anim.finished) continue;
      anim.paused = true;
      if (!pausedEventSprites.contains(sprite)) pausedEventSprites.push(sprite);
    }
  }

  function dispatchToStageScripts(event:ScriptEvent):Void
  {
    if (currentStage == null) return;
    ScriptEventDispatcher.callEvent(currentStage, event);
    currentStage.dispatchToCharacters(event);
  }

  function resetEventState():Void
  {
    customEvents.clear();
    eventAnimations = [];
    if (currentStage == null) return;
    currentStage.songEvents = songEvents;
    for (sprite in stageSprites())
    {
      if (Std.isOfType(sprite, funkin.play.stage.Bopper)) cast(sprite, funkin.play.stage.Bopper).canPlayOtherAnims = true;
    }
    currentStage.onEventReset();
    currentStage.dispatchToCharacters(new SongRetryEvent(currentDifficulty));
  }

  override public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    if (!noEvents || event.type == ScriptEventType.UPDATE)
    {
      super.dispatchEvent(event);

      if (currentStage != null)
      {
        ScriptEventDispatcher.callEvent(currentStage, event);

        currentStage.dispatchToCharacters(event);
      }
    }
    if (finish) event.finish();
  }

  var previousNoteTime:Float = 0;
  var previousNotes:Array<SongNoteData> = [
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null
  ];

  function processNotes():Void
  {
    var notes:Array<SongNoteData> = currentNotes;
    if (notes == null) return;

    var dad:BaseCharacter = currentStage.getDad();
    var bf:BaseCharacter = currentStage.getBoyfriend();

    for (i in cachedNoteIndex...notes.length)
    {
      var note = notes[i];
      if (note.time > conductorInUse.songPosition || note.time < previousNoteTime) continue;

      var isPlayer = note.getStrumlineIndex() == 0;
      var char:BaseCharacter = isPlayer ? bf : dad;

      if (char != null)
      {
        previousNotes[note.data] = note;
        playSingAnimation(note);
      }
      cachedNoteIndex = i + 1;
    }

    previousNoteTime = conductorInUse.songPosition;

    // Hold notes
    for (note in previousNotes)
    {
      if (note == null) continue;
      if (note.length <= 0 || note.time + note.length < conductorInUse.songPosition || note.time > conductorInUse.songPosition) continue;

      var isPlayer = note.getStrumlineIndex() == 0;
      var char:BaseCharacter = isPlayer ? bf : dad;

      if (char != null) char.holdTimer = 0;
    }
  }

  var _cameraTarget:FlxPoint = new FlxPoint();
  var _autoSeekTimer:Float = 0;

  static inline var SEEK_SETTLE_SEC:Float = 0.15;
  static inline var SEEK_REPLAY_INTERVAL_SEC:Float = 0.25;

  var seekReplayCooldown:Float = 0;
  var _wasRelative:Bool = false;
  var _shouldResetCameraPosition:Bool = false;

  override public function update(elapsed:Float):Void
  {
    editSoundPlayed = false;
    funkin.ui.debug.cameraeditor.components.BaseEventContainer.editorFrame++;
    funkin.util.HaxeUITextHistory.update();

    if (cameraReplayPending)
    {
      cameraReplayDelay -= elapsed;
      if (cameraReplayDelay <= 0)
      {
        cameraReplayPending = false;
        replayCameraTimeline(conductorInUse.songPosition, true);
      }
    }
    if (criticalFailure) return;

    if (uiScaleDirty && !FlxG.mouse.pressed)
    {
      uiScaleDirty = false;
      ChartEditorScaleMode.apply(uiScale);
    }

    Preferences.debugDisplay == DebugDisplayMode.Off ? menubar.paddingLeft = null : menubar.paddingLeft = 256;

    if (seekReplayCooldown > 0) seekReplayCooldown -= elapsed;

    if (autoSeek)
    {
      _autoSeekTimer += elapsed;

      if (_autoSeekTimer >= SEEK_SETTLE_SEC)
      {
        autoSeek = false;
        _autoSeekTimer = 0;
        replayCameraTimeline(conductorInUse.songPosition);
      }
    }

    if (currentStage != null)
    {
      currentStage.vcamPoint = cameraRect.vcamPoint;
      vCamDebug.x = cameraRect.vcamPoint.x;
      vCamDebug.y = cameraRect.vcamPoint.y;
    }

    conductorInUse.update();

    syncSnapAltState();

    // TODO: sync vocals if they desync, im just too lazy to put this in rn
    if (currentInstrumental != null && currentInstrumental.playing)
    {
      processEvents();
      processNotes();
      timeline.songPosition = conductorInUse.songPosition;
    }
    else if (currentVocals.length > 0 && currentVocals[0].playing)
    {
      for (vocal in currentVocals)
      {
        if (vocal.playing) vocal.pause();
      }
    }

    syncCustomEventPause(currentInstrumental != null && currentInstrumental.playing);

    if (timeline != null && timeline.viewport != null)
    {
      timeline.viewport.tick(elapsed);
      timeline.viewport.handleTrackpadScroll();
    }
    if (mainView != null && (FlxG.mouse.deltaWheel.x != 0 || FlxG.mouse.deltaWheel.y != 0) && !isCursorOverHaxeUI) mainView.handleTrackpadScroll();

    super.update(elapsed);

    _cameraTarget.x = FlxMath.lerp(_cameraTarget.x, goToPoint.x, 0.8);
    _cameraTarget.y = FlxMath.lerp(_cameraTarget.y, goToPoint.y, 0.8);

    cameraRect.isRelative = isCameraRelative;
    cameraRect.relativeZoom = relativeZoom;

    FlxG.camera.scroll.copyFrom(_cameraTarget);

    if (!isCameraRelative)
    {
      if (_wasRelative)
      {
        var safeCameraRectZoom:Float = (cameraRect.zoom != 0) ? cameraRect.zoom : 1.0;

        // Leaving relative mode: remove the virtual zoom multiplier from the editor camera.
        FlxG.camera.zoom /= safeCameraRectZoom;

        // Re-apply non-relative rectangle sizing rules immediately.
        cameraRect.zoom = cameraRect.zoom;
      }

      _wasRelative = false;
      camGame.zoom = FlxG.camera.zoom;

      // subtract the vcam point since it moves everything
      FlxG.camera.scroll.x -= cameraRect.vcamPoint.x;
      FlxG.camera.scroll.y -= cameraRect.vcamPoint.y;

      camGame.scroll.copyFrom(FlxG.camera.scroll);
    }
    else
    {
      if (!_wasRelative)
      {
        _wasRelative = true;
        cameraRect.zoom = cameraRect.zoom;
      }
      FlxG.camera.zoom = cameraRect.zoom * relativeZoom;
      camGame.zoom = relativeZoom;

      // Keep camGame offset based only on pan scroll, never cameraRect.zoom.
      // Compensate on FlxG.camera scroll instead since it includes the extra cameraRect zoom.
      var zoomFactor:Float = (camGame.zoom != 0) ? (FlxG.camera.zoom / camGame.zoom) : 1.0;
      if (zoomFactor != 0)
      {
        FlxG.camera.scroll.set(_cameraTarget.x / zoomFactor, _cameraTarget.y / zoomFactor);
      }
      else
      {
        FlxG.camera.scroll.copyFrom(_cameraTarget);
      }
      camGame.scroll.copyFrom(_cameraTarget);
    }

    for (camera in [FlxG.camera, camGame])
    {
      camera.scroll.x += (gameplayWidth - camera.width) / 2;
      camera.scroll.y += (gameplayHeight - camera.height) / 2;
    }

    if (_shouldResetCameraPosition)
    {
      _shouldResetCameraPosition = false;
      if (fitCameraToViewport)
      {
        applyCameraViewportScale();
      }
      else
      {
        onResetCameraZoom(null);
        onResetCameraScroll(null);
      }
    }

    handleKeybinds(elapsed);

    this.updatePropertiesPanel(elapsed);
  }

  function handleKeybinds(elapsed:Float):Void
  {
    //
    // Click Sounds
    //
    if (FlxG.mouse.justPressed || FlxG.mouse.justPressedRight)
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/editors/chart-editor/charting-sounds/click-down'));
    }
    if (FlxG.mouse.justReleased || FlxG.mouse.justReleasedRight)
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/editors/chart-editor/charting-sounds/click-up'));
    }

    //
    // Timeline Keybinds
    //
    if (InputUtil.allPressedWithDebounce([SHIFT, A]) && !InputUtil.anyPressed([CONTROL, ALT]))
    {
      addEventMenu.show();
    }

    // NOTE: Menubar commands are handled in `onScreenKeyDown()`
  }

  /**
   * Builds the current stage based on the current song metadata.
   */
  public function buildStage():Void
  {
    pausedEventSprites = [];
    eventAnimations = [];
    invalidateCameraReplay();
    cachedEventIndex = 0;
    cachedNoteIndex = 0;
    completedEvents = [];
    previousNotes = [
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null
    ];

    remove(cameraRect);
    if (currentSongMetadata == null) return;
    var stageID = currentSongMetadata.playData.stage;

    previousTime = 0;
    songEvents = currentSongChartData.events;

    if (currentStage != null)
    {
      currentStage.vcamPoint = null;
      ScriptEventDispatcher.callEvent(currentStage, new ScriptEvent(DESTROY, false));
      remove(currentStage);
      currentStage.kill();
      currentStage = null;
    }

    currentStage = StageRegistry.instance.fetchEntry(stageID);

    if (currentStage == null)
    {
      throw 'Could not retrieve stage: $stageID';
    }

    currentStage.revive();

    add(currentStage);
    currentStage.vcamPoint = cameraRect.vcamPoint;
    currentStage.onCreate(null);

    var songCharacterData = currentSongMetadata.playData.characters;

    if (songCharacterData == null) return;

    var gf:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(songCharacterData.girlfriend);

    var dad:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(songCharacterData.opponent);

    var bf:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(songCharacterData.player);

    FlxG.camera.filters = [];

    var buildChar:Null<BaseCharacter>->CharacterType->Void = (char, charType) ->
    {
      if (char == null) return;

      char.currentStage = currentStage;
      char.debug = true;

      char.onCreate(null);

      // Needs to come AFTER `onCreate()` so that stuff in scripts work properly!!!
      // Examples include Nene's A-Bot and the Week 7 rimlight shader.
      currentStage.addCharacter(char, charType);

      char.onUpdate(null);
      char.onAdd(null);
      cast(char.animation, FunkinAnimationController).shouldUseConductorSync = true;
    };

    buildChar(gf, GF);
    buildChar(bf, BF);
    buildChar(dad, DAD);

    funkin.modding.ScriptGuard.run(currentStage, 'a stage reset', currentStage.resetStage);
    currentStage.refresh();

    if (!fitCameraToViewport)
    {
      goToPoint.x = 0;
      goToPoint.y = 0;

      FlxG.camera.scroll.x = 0;
      FlxG.camera.scroll.y = 0;
    }

    trace('Built stage: ' + stageID);
    add(cameraRect);
    cameraRect.currentStage = currentStage;

    cameraRect.zoom = currentStage.camZoom;
    defaultStageZoom = currentStage.camZoom;
    resetScrollPosition();
    _shouldResetCameraPosition = true;

    resetEventState();
  }

  function resetScrollPosition()
  {
    cameraRect.setFocusPoint(cameraRect.defaultPosition.x, cameraRect.defaultPosition.y, true);
  }

  function autosavePerCrash(message:String)
  {
    trace('Crashed the game for the reason: ' + message);

    if (!saved)
    {
      trace("You haven't saved recently, so a backup will be made.");
      saveBackup();
    }

    writePreferences(!saved);
  }

  function windowClose(exitCode:Int)
  {
    trace('Closing the game window.');

    if (!saved)
    {
      trace("You haven't saved recently, so a backup will be made.");
      saveBackup();
    }

    writePreferences(!saved);
  }

  /**
   * Updates the list of recently opened charts in the `File->Open Recent` menu.
   */
  public function populateOpenRecentMenu():Void
  {
    if (menubarOpenRecent == null) return;

    #if sys
    menubarOpenRecent.removeAllComponents();

    var hasRecentFiles:Bool = false;

    for (chartPath in previousWorkingFilePaths)
    {
      if (chartPath == null) continue;

      var menuItemRecentChart:MenuItem = new MenuItem();
      menuItemRecentChart.text = chartPath;
      menuItemRecentChart.onClick = onMenubarOpenRecent.bind(_, chartPath);

      if (!FileUtil.fileExists(chartPath))
      {
        trace('Previously loaded chart file (${chartPath.toString()}) does not exist, disabling link...');
        menuItemRecentChart.disabled = true;
      }
      else
      {
        menuItemRecentChart.disabled = false;
      }

      menubarOpenRecent.addComponent(menuItemRecentChart);

      hasRecentFiles = true;
    }

    menubarOpenRecent.disabled = !hasRecentFiles;
    #else
    menubarOpenRecent.hide();
    #end
  }

  /**
   * Updates the list of variations in the `File->Load Variation` menu.
   */
  public function populateLoadVariationMenu():Void
  {
    if (menubarLoadVariation == null) return;
    if (songMetadatas == null || songMetadatas.size() == 0)
    {
      menubarLoadVariation.disabled = true;
      return;
    };

    menubarLoadVariation.removeAllComponents();

    var variations:Array<String> = songMetadatas.keyValues();
    var hasAdditionalVariations = variations.length > 1;

    if (hasAdditionalVariations)
    {
      variations.sort(SortUtil.defaultsThenAlphabetically.bind(Constants.DEFAULT_VARIATION_LIST));
      for (variation in variations)
      {
        var menuItemVariation:MenuOptionBox = new MenuOptionBox();
        menuItemVariation.id = variation;
        menuItemVariation.text = variation.toTitleCase();
        menuItemVariation.componentGroup = 'variation';
        if (variation == currentVariation) menuItemVariation.selected = true;
        menuItemVariation.onClick = function(_:MouseEvent):Void
        {
          switchVariation(variation);
        }
        menubarLoadVariation.addComponent(menuItemVariation);
      }
    }

    menubarLoadVariation.disabled = !hasAdditionalVariations;
  }

  /**
   * Switch the Camera Editor to a different variation.
   * @param target The variation to switch to.
   */
  public function switchVariation(target:String):Void
  {
    this.currentVariation = target;

    // Maybe make this changeable in the ui?
    currentDifficulty = (target == 'erect') ? 'nightmare' : 'hard';

    onChartLoaded();
  }

  /**
   * Modify the title of the game window to reflect the current state of the editor.
   */
  public function updateWindowTitle():Void
  {
    var inner:String = 'New File';
    var cwfp:Null<String> = currentWorkingFilePath;
    if (cwfp != null)
    {
      inner = cwfp;
    }
    if (currentWorkingFilePath == null || !saved)
    {
      inner += '*';
    }
    WindowUtil.setWindowTitle('Friday Night Funkin\' Camera Editor - ${inner}');
  }

  /**
   * Only enable the "Save Chart" menu item if a chart already on disk is loaded.
   */
  function applyCanQuickSave():Void
  {
    if (menubarItemSave == null) return;

    if (currentWorkingFilePath == null)
    {
      menubarItemSave.disabled = true;
    }
    else
    {
      menubarItemSave.disabled = false;
    }
  }

  /**
   * Automatically goes through and calls render on everything you added.
   */
  override public function draw():Void
  {
    if (criticalFailure) return;

    super.draw();
  }

  function resetWindowTitle():Void
  {
    WindowUtil.setWindowTitle('Friday Night Funkin\'');
  }

  function saveBackup()
  {
    FileUtil.createDirIfNotExists(BACKUPS_PATH);

    this.exportCurrentChartToFNFC(true, null, function(path:String)
    {
      notifyChange('Auto-Save', 'A Backup of this Chart has been made.');
    }, function()
    {
      // Failed to save backup?
    });
  }

  /**
   * Read preferences for the Camera Editor from the user's save data.
   */
  public function loadPreferences():Void
  {
    var save:Save = Save.instance;

    if (previousWorkingFilePaths[0] == null)
    {
      previousWorkingFilePaths = [null].concat(save.cameraEditorPreviousFiles.value);
    }
    else
    {
      previousWorkingFilePaths = [currentWorkingFilePath].concat(save.cameraEditorPreviousFiles.value);
    }

    uiScale = save.chartEditorUIScale.value;
    playThemeMusic = save.chartEditorThemeMusic.value;
    instrumentalVolume = save.chartEditorInstVolume.value;
    playerVocalVolume = save.chartEditorPlayerVoiceVolume.value;
    opponentVocalVolume = save.chartEditorOpponentVoiceVolume.value;
  }

  public function applySavedUIPreferences():Void
  {
    var save:Save = Save.instance;

    var relView = save.cameraEditorRelativeView.value;
    var extBounds = save.cameraEditorExtendedBounds.value;
    var passe = save.cameraEditorPassepartout.value;
    var passeAlpha = save.cameraEditorPassepartoutTransparency.value;
    var bop = save.cameraEditorBopping.value;

    if (menubarItemRelativeView != null) menubarItemRelativeView.selected = relView;
    if (menubarItemExtendedBounds != null) menubarItemExtendedBounds.selected = extBounds;
    if (menubarItemPassepartout != null) menubarItemPassepartout.selected = passe;
    if (menubarSliderPassepartoutTransparency != null) menubarSliderPassepartoutTransparency.pos = passeAlpha;
    if (menubarItemDoBopping != null) menubarItemDoBopping.selected = bop;

    isCameraRelative = relView;
    showCameraExtendedBounds = extBounds;
    showCameraPassepartout = passe;
    cameraPassepartoutTransparency = passeAlpha;
    doBopping = bop;

    if (timeline?.toolbar != null)
    {
      timeline.toolbar.ddAutoScroll.selectedIndex = save.cameraEditorAutoScrollMode.value;
      timeline.toolbar.chkSnap.selected = save.cameraEditorSnapEnabled.value;
      timeline.toolbar.zoomSlider.pos = save.cameraEditorZoomLevel.value;
    }
  }

  /**
   * Write preferences for the Camera Editor to the user's save data.
   *
   * @param hasBackup Whether or not we saved a backup, which we should prompt the user to load next session.
   */
  public function writePreferences(hasBackup:Bool):Void
  {
    var save:Save = Save.instance;

    // Can't use filter() because of null safety checking!
    trace('Saving previous files: ${previousWorkingFilePaths.toString()}');
    var filteredWorkingFilePaths:Array<String> = [];
    for (chartPath in previousWorkingFilePaths) if (chartPath != null) filteredWorkingFilePaths.push(chartPath);
    save.cameraEditorPreviousFiles.value = filteredWorkingFilePaths;

    if (hasBackup) trace('Queuing backup prompt for next time!');
    save.cameraEditorHasBackup.value = hasBackup;
    trace(save.cameraEditorHasBackup.value);

    save.cameraEditorRelativeView.value = isCameraRelative;
    save.cameraEditorExtendedBounds.value = showCameraExtendedBounds;
    save.cameraEditorPassepartout.value = showCameraPassepartout;
    save.cameraEditorPassepartoutTransparency.value = cameraPassepartoutTransparency;
    save.cameraEditorBopping.value = doBopping;

    if (timeline?.toolbar != null)
    {
      save.cameraEditorAutoScrollMode.value = timeline.toolbar.ddAutoScroll.selectedIndex;
      save.cameraEditorSnapEnabled.value = timeline.toolbar.chkSnap.selected;
      save.cameraEditorZoomLevel.value = timeline.toolbar.zoomSlider.pos;
    }

    // save.cameraEditorTheme.value = currentTheme;

    save.chartEditorUIScale.value = uiScale;
    save.chartEditorThemeMusic.value = playThemeMusic;
    save.chartEditorInstVolume.value = instrumentalVolume;
    save.chartEditorPlayerVoiceVolume.value = playerVocalVolume;
    save.chartEditorOpponentVoiceVolume.value = opponentVocalVolume;
  }

  /**
   * Send a notification. about a change.
   * TODO: Redudant with CameraEditorNotificationHandler?
   *
   * @param change The title of the notification.
   * @param notif The body of the notification.
   * @param isError Whether it is an error, or just an info notification.
   */
  public function notifyChange(change:String, notif:String, isError:Bool = false):Void
  {
    NotificationManager.instance.addNotification({
      title: change,
      body: notif,
      type: isError ? NotificationType.Error : NotificationType.Info
    });
  }

  /**
   * Select a song event from the current chart data by its index.
   * @param index The index of the event to select.
   */
  public function selectSongEventByIndex(index:Int):Void
  {
    var selectedEvent:SongEventData = currentSongChartData.events[index];
    this.selectedSongEvent = selectedEvent;
  }

  /**
   * Ensure everything gets populated once the `songData` is loaded from a chart.
   */
  public function onChartLoaded():Void
  {
    undoHistory = [];
    redoHistory = [];
    commandHistoryDirty = true;
    populateLoadVariationMenu();
    loadCurrentInstrumentalAndVocals();
    buildStage();
    updateWindowTitle();
    timeline.viewport.layers = [];
    timeline.viewport.selectedLayerIndex = 0;
    loadTimeline();
    promptAutoSortLayersIfNeeded();
  }

  /**
   * If the loaded chart has only a single layer AND any of its camera events overlap in time,
   * prompt the user to auto-sort events onto separate layers grouped by event type.
   */
  function promptAutoSortLayersIfNeeded():Void
  {
    if (autoSortLayersDialog != null) return;
    if (timeline.viewport.layers.length != 1) return;
    if (currentSongChartData == null) return;

    var cameraEvents:Array<SongEventData> = currentSongChartData.events.filter(e -> e.eventKind == 'FocusCamera' || e.eventKind == 'ZoomCamera');
    if (!hasOverlappingCameraEvents(cameraEvents)) return;

    var stepMs:Float = conductorInUse.stepLengthMs;
    var plan:AutoSortPlan = AutoSortLayersCommand.planSort(currentSongChartData.events, stepMs);
    var currentLayer:TimelineLayerData = timeline.viewport.layers[0];
    var defaultLayer:TimelineLayerData = AutoSortLayersCommand.findDefaultLayer(timeline.viewport.layers);

    var afterRows:Array<AutoSortPreviewRow> = [{
      name: defaultLayer.name,
      color: defaultLayer.color,
      events: []
    }];
    for (i => planLayer in plan.layers)
    {
      afterRows.push({
        name: planLayer.name,
        color: AutoSortLayersCommand.colorForPlanLayer(i),
        events: planLayer.events
      });
    }

    var preview:AutoSortPreview = {
      beforeRows: [{
        name: currentLayer.name,
        color: currentLayer.color,
        events: cameraEvents
      }],
      afterRows: afterRows
    };

    var dialog:AutoSortLayersConfirmDialog = new AutoSortLayersConfirmDialog(preview, timeline.songLength, stepMs, () -> performAutoSortLayersByType());
    dialog.showDialog(true);
    autoSortLayersDialog = dialog;
    dialog.onDialogClosed = (_) -> autoSortLayersDialog = null;
  }

  /**
   * Run the auto-sort layers command. Used by the auto-prompt's confirm callback
   * and by the menu-bar item.
   */
  function performAutoSortLayersByType():Void
  {
    this.performCommand(new AutoSortLayersCommand());
  }

  /**
   * Whether any two FocusCamera/ZoomCamera events have overlapping time intervals.
   * Treats zero-duration events as point events (non-overlapping at boundaries).
   */
  function hasOverlappingCameraEvents(events:Array<SongEventData>):Bool
  {
    if (events.length < 2) return false;

    var stepMs:Float = conductorInUse.stepLengthMs;
    var sorted:Array<SongEventData> = events.copy();
    sorted.sort(SortUtil.eventDataByActivationTime.bind(FlxSort.ASCENDING));

    // Sorted by start time, so checking each event against its immediate successor is sufficient:
    // if sorted[i] overlaps any sorted[j] (j > i+1), it must also overlap sorted[i+1].
    for (i in 0...sorted.length - 1)
    {
      var aEnd:Float = sorted[i].time + TimelineUtil.getEventDurationSteps(sorted[i]) * stepMs;
      if (sorted[i + 1].time < aEnd) return true;
    }
    return false;
  }

  function applyCameraViewportScale():Void
  {
    if (!fitCameraToViewport)
    {
      for (camera in [camRelative, camGame])
      {
        camera.setSize(FlxG.width, FlxG.height);
        camera.flashSprite.scaleX = camera.flashSprite.scaleY = 1.0;
        camera.x = 0;
        camera.y = 0;
      }

      return;
    }
    else
    {
      var timelineHeight:Float = (timeline.toolbar.height / 2) + timeline.viewport.height;
      if (timelineHeight <= 0) return;

      var freeHeight:Float = FlxG.height - menubar.height - timelineHeight;
      var offset:Float = (menubar.height - timelineHeight) / 2;
      var scale:Float = freeHeight / gameplayHeight;

      // Fitted, the cameras show exactly what the gameplay camera would.
      for (camera in [camRelative, camGame])
      {
        camera.setSize(Std.int(gameplayWidth), Std.int(gameplayHeight));
        camera.flashSprite.scaleX = camera.flashSprite.scaleY = scale;
        camera.x = (FlxG.width - gameplayWidth) / 2;
        camera.y = offset + (FlxG.height - gameplayHeight) / 2;
      }
    }
  }

  /**
   * Loads all the events into the timeline so it can display and edit them.
   */
  public function loadTimeline():Void
  {
    timeline.setEvents(currentSongChartData.events);
    timeline.setSubBeats(currentSongChartData.editorData?.subBeats);
    timeline.setConductor(conductorInUse);
  }

  function registerTimelineEvents():Void
  {
    timeline.viewport.registerEvent(MouseEvent.RIGHT_MOUSE_DOWN, _ -> addEventMenu.show());
    timeline.viewport.registerEvent(TimelineEvent.EVENT_SELECTED, (e:TimelineEvent) -> selectedSongEvents = e.eventsData ?? []);
    timeline.viewport.registerEvent(TimelineEvent.SEEK, (e:TimelineEvent) -> setTimePosition(e.seekPositionMs));

    timeline.viewport.registerEvent(TimelineEvent.EVENTS_MOVED, function(e:TimelineEvent)
    {
      var children:Array<CameraEditorCommand> = [];
      var finalSelection:Array<SongEventData> = [];
      var resized:Bool = false;
      for (d in e.moveDeltas)
      {
        children.push(
          new MoveResizeEventCommand(
            d.event,
            d.oldTime,
            d.oldDuration,
            d.oldLayerName,
            d.newTime,
            d.newDuration,
            d.newLayerName,
            d.easeChanged ?? false,
            d.oldEase,
            d.newEase
          )
        );
        finalSelection.push(d.event);
        if (d.oldDuration != d.newDuration || d.easeChanged == true) resized = true;
      }

      var verb:String = resized ? 'Resize' : 'Move';
      this.performCommand(new CompoundCommand(children, '$verb ${children.length} Events', finalSelection));
      this.loadSelectedSongEvent();

      songEvents.sort(SortUtil.eventDataByTime.bind(FlxSort.ASCENDING));
      cachedEventIndex = 0;
      completedEvents = [];
    });

    timeline.viewport.registerEvent(UIEvent.RESIZE, function(_:UIEvent):Void
    {
      applyCameraViewportScale();
    });

    timeline.toolbar.btnTogglePlayback.registerEvent(UIEvent.CHANGE, function(_:UIEvent):Void
    {
      if (currentInstrumental == null)
      {
        timeline.toolbar.btnTogglePlayback.selected = false;
        return;
      }
      if (timeline.toolbar.btnTogglePlayback.selected)
      {
        playAudioPlayback();
      }
      else
      {
        pauseAudioPlayback();
      }
    });

    timeline.registerEvent(TimelineEvent.LAYER_ADDED, function(e:TimelineEvent)
    {
      var cmd = new AddLayerCommand(e.layerData, e.layerIndex);
      this.performCommand(cmd);
    });

    timeline.registerEvent(TimelineEvent.LAYER_REMOVED, function(e:TimelineEvent)
    {
      var layerName:String = e.layerData.name;

      // note/todo: should find a way to get how many events are in each layer easier than this
      var eventCount:Int = 0;
      for (event in currentSongChartData.events)
      {
        var editorLayer = event.editorLayer ?? 'Default';
        if (editorLayer == layerName) eventCount++;
      }

      if (eventCount > 0)
      {
        if (deleteLayerConfirmDialog == null)
        {
          var dialog = new DeleteLayerConfirmDialog(layerName, eventCount, () ->
          {
            var cmd = new FlattenLayerCommand(e.layerData, e.layerIndex);
            this.performCommand(cmd);
          }, () ->
            {
              var cmd = new RemoveLayerCommand(e.layerData, e.layerIndex);
              this.performCommand(cmd);
            });
          dialog.showDialog(true);
          deleteLayerConfirmDialog = dialog;
          dialog.onDialogClosed = (_) -> deleteLayerConfirmDialog = null;
        }
      }
      else
      {
        var cmd = new RemoveLayerCommand(e.layerData, e.layerIndex);
        this.performCommand(cmd);
      }
    });

    timeline.registerEvent(TimelineEvent.LAYER_RENAMED, function(e:TimelineEvent)
    {
      var cmd:RenameLayerCommand = new RenameLayerCommand(e.layerData, e.oldLayerName, e.newLayerName);
      this.performCommand(cmd);
    });

    timeline.registerEvent(TimelineEvent.LAYER_MOVED, (e:TimelineEvent) -> this.performCommand(new MoveLayerCommand(e.layerData, e.oldLayerIndex, e.layerIndex)));

    timeline.registerEvent(
      TimelineEvent.DEFAULT_LAYER_PROTECTED,
      (_:TimelineEvent) -> this.warning('Default Layer', 'Default layer cannot be renamed or removed')
    );

    timeline.registerEvent(TimelineEvent.LAYER_NAME_INVALID, (e:TimelineEvent) -> this.warning('Invalid Layer Name', e.message ?? 'Layer name is invalid.'));
  }

  var shouldResetScroll:Bool = false;

  /**
   * Loads the current instrumental and vocal tracks based on the current variation and song metadata.
   */
  public function loadCurrentInstrumentalAndVocals():Void
  {
    if (currentSongMetadata == null) return;
    if (audioInstTrackData == null) return;
    if (audioInstTrackData.get(currentVariation) == null) return;

    currentInstrumental?.stop();
    timeline.isPlaying = false;
    currentInstrumental?.destroy();
    currentInstrumental = null;

    for (vocal in currentVocals)
    {
      vocal.stop();
      vocal.destroy();
    }

    currentVocals = [];
    playerVocals = [];

    var instData:Null<Bytes> = audioInstTrackData.get(currentVariation);
    if (instData != null) currentInstrumental = SoundUtil.buildSoundFromBytes(instData, true);
    if (currentInstrumental == null)
    {
      trace('Failed to decode instrumental for variation "$currentVariation"');
      return;
    }

    currentInstrumental.onComplete = function()
    {
      timeline.isPlaying = false;
      shouldResetScroll = true;
      invalidateCameraReplay();
      cachedEventIndex = 0;
      cachedNoteIndex = 0;
      completedEvents = [];

      syncTogglePlaybackButton();
      previousNotes = [
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null
      ];
    };

    var buildVocal:(Null<Array<String>>, Bool) -> Void = (voiceIds:Null<Array<String>>, isPlayer:Bool) ->
    {
      for (voiceId in voiceIds)
      {
        var trackKeySuffix:String = (currentVariation.isBlank() || currentVariation == Constants.DEFAULT_VARIATION) ? '' : '-${currentVariation}';
        var trackKey:String = '$voiceId$trackKeySuffix';
        // For example, for voice ID "bf" on variation "pico", the file name would be "Voices-bf-pico.ogg"

        var vocalData:Null<Bytes> = audioVocalTrackData.get(trackKey);
        var vocalSound:Null<FunkinSound> = SoundUtil.buildSoundFromBytes(vocalData, true);
        if (vocalSound != null)
        {
          currentVocals.push(vocalSound);
          if (isPlayer) playerVocals.push(vocalSound);
        }
        else
        {
          trace('Missing vocal track "$trackKey" (available: ${audioVocalTrackData.keyValues()})');
        }
      }
    };

    var currentCharactersData:SongCharacterData = currentSongMetadata.playData.characters;
    // Default to the character ID if the array is null, but NOT if the array is empty.
    buildVocal(currentCharactersData.playerVocals ?? [currentCharactersData.player], true);
    buildVocal(currentCharactersData.opponentVocals ?? [currentCharactersData.opponent], false);
    if (currentVocals.length == 0) // Try to load legacy vocals if none are loaded
    {
      buildVocal([''], true);
    }
    applyAudioVolumes();

    trace('    Instrumental:' + (currentInstrumental != null ? ' Loaded' : ' Missing'));
    trace('    Vocals: ' + currentVocals.length + ' loaded');

    if (FlxG.sound.music != null && FlxG.sound.music.playing)
    {
      FlxG.sound.music.stop();
      FlxG.sound.music = null;
    }

    FlxG.sound.music = currentInstrumental;

    conductorInUse.forceBPM(null);
    conductorInUse.instrumentalOffset = currentSongMetadata.offsets.instrumental;
    conductorInUse.mapTimeChanges(currentSongMetadata.timeChanges);
    timeline.songLength = currentInstrumental.length;
    timeline.songPosition = 0;
    timeline.setConductor(conductorInUse);
  }

  /**
   * Toggles playback of the current instrumental and vocal tracks.
   *
   * @param forceStop If true, playback will be stopped regardless of the current playing/paused state.
   */
  public function togglePlayback(forceStop:Bool = false):Void
  {
    if (currentInstrumental == null) return;

    if (currentInstrumental.playing || forceStop)
    {
      pauseAudioPlayback();
    }
    else
    {
      playAudioPlayback();
    }

    trace(currentInstrumental.playing ? 'Toggled playback ON' : 'Toggled playback OFF');
  }

  function playAudioPlayback():Void
  {
    if (currentInstrumental == null) return;

    var atEnd:Bool = shouldResetScroll || currentInstrumental.time >= currentInstrumental.length - conductorInUse.stepLengthMs;

    if (atEnd)
    {
      shouldResetScroll = false;
      setTimePosition(0, true);
    }

    currentInstrumental.play(false, currentInstrumental.time);
    for (vocal in currentVocals)
    {
      vocal.time = currentInstrumental.time;
      vocal.play(false, vocal.time);
    }
    timeline.isPlaying = true;
    syncTogglePlaybackButton();
  }

  function pauseAudioPlayback():Void
  {
    if (currentInstrumental == null) return;

    currentInstrumental.pause();
    for (vocal in currentVocals)
    {
      vocal.pause();
    }
    timeline.isPlaying = false;
    syncTogglePlaybackButton();
  }

  function syncSnapAltState():Void
  {
    timeline.toolbar.chkSnap.shiftActive = FlxG.keys.pressed.ALT && timeline.viewport.hitTest(Screen.instance.currentMouseX, Screen.instance.currentMouseY);
  }

  function syncTogglePlaybackButton():Void
  {
    timeline.toolbar.btnTogglePlayback.selected = currentInstrumental != null && currentInstrumental.playing;
  }

  var lastSeekReplay:Float = 0;
  var autoSeek:Bool = false;
  var noEvents:Bool = false;

  /**
   * Sets the time position of the current instrumental and vocal tracks.
   * If `forceReplay` is false, the camera timeline will only replay if the seek is large enough (greater than 250m)
   *
   * @param position The time position to set, in milliseconds.
   * @param forceReplay Forcibly replay the timeline, ignoring optimizations
   */
  public function setTimePosition(position:Float, forceReplay:Bool = false):Void
  {
    if (currentInstrumental == null) return;

    currentInstrumental.time = position;
    for (vocal in currentVocals)
    {
      vocal.time = position;
    }

    if (!forceReplay)
    {
      var diff = Math.abs(position - lastSeekReplay);
      autoSeek = true;
      _autoSeekTimer = 0;
      noEvents = true;

      if (diff > SEEK_TOLERANCE_MS && seekReplayCooldown <= 0)
      {
        seekReplayCooldown = SEEK_REPLAY_INTERVAL_SEC;
        lastSeekReplay = position;
        replayCameraTimeline(position);
      }
    }
    else
    {
      replayCameraTimeline(position, true);
    }
    timeline.songPosition = position;
  }

  function playSingAnimation(note:SongNoteData):Void
  {
    if (currentStage == null) return;

    var isPlayer = note.getStrumlineIndex() == 0;
    var char:BaseCharacter = isPlayer ? currentStage.getBoyfriend() : currentStage.getDad();

    if (char != null)
    {
      var noteSprite = new NoteSprite(null);
      noteSprite.noteData = note;
      noteSprite.kind = note.kind;
      var event:HitNoteScriptEvent = new HitNoteScriptEvent(noteSprite, 0.0, 0, 'perfect', false, 0);
      currentStage.dispatchToCharacters(event);
    }
  }

  public function replayCameraTimeline(position:Float, full:Bool = false):Void
  {
    if (cameraRect == null) return;

    if (currentSongChartData == null) return;

    var incremental:Bool = !full && replayPosition >= 0 && position >= replayPosition;
    var fromPosition:Float = replayPosition;

    noEvents = true;

    if (!incremental)
    {
      resetEventState();

      cameraRect.cancelAllTweens();
      cameraRect.zoom = defaultStageZoom;
      cameraRect.setFocusPoint(cameraRect.defaultPosition.x, cameraRect.defaultPosition.y, true);

      cameraRect.hudCameraZoomIntensity = (Constants.DEFAULT_BOP_INTENSITY - 1.0) * 2.0;
      cameraRect.cameraBopIntensity = Constants.DEFAULT_BOP_INTENSITY;
      cameraRect.cameraZoomRate = Constants.DEFAULT_ZOOM_RATE;

      conductorInUse.update(0);
      cameraRect.update(0);

      previousNoteTime = 0;

      replayBfAnimTime = null;
      replayDadAnimTime = null;
      replayBfAnimWindowEnd = -1;
      replayDadAnimWindowEnd = -1;
    }

    var soundsBeforeReplay:Array<flixel.sound.FlxSound> = [for (sound in FlxG.sound.list.members) if (sound != null && sound.playing) sound];
    FunkinSound.suppressOneShots = true;
    stageSpritesCache = stageSprites();

    if (songEvents != null && songEvents.length > 0)
    {
      var replayEvents:Array<SongEventData> = songEvents.filter(function(eventData:SongEventData):Bool
      {
        if (eventData == null) return false;

        var activationTime:Float = eventData.getActivationTime(conductorInUse);
        if (incremental && activationTime <= fromPosition) return false;

        return activationTime <= position;
      });

      replayEvents.sort((a, b) -> FlxSort.byValues(FlxSort.ASCENDING, a.getActivationTime(conductorInUse), b.getActivationTime(conductorInUse)));

      for (eventData in replayEvents)
      {
        conductorInUse.update(eventData.getActivationTime(conductorInUse));
        cameraRect.update(0);

        switch (eventData.eventKind)
        {
          case 'FocusCamera':
            cameraRect.handleFocusCamera(eventData);
          case 'ZoomCamera':
            cameraRect.handleZoomCamera(defaultStageZoom, eventData);
          case 'SetCameraBop':
            handleSetCameraBopEvent(eventData, false);
          case 'PlayAnimation':
            handlePlayAnimationEvent(eventData);
            trackPlayAnimationEvent(eventData);
          default:
            if (doSongEvents)
            {
              dispatchScriptSongEvent(eventData);
              if (eventData.eventKind == CustomSongEvent.KIND) customEvents.start(eventData, conductorInUse);
            }
        }
      }

      customEvents.update(position, dispatchReplayedCustomEvent, true, true);

      if (!incremental) cachedEventIndex = 0;
      advanceEventIndex(position);
    }

    var notes:Array<SongNoteData> = currentNotes;
    var dad:BaseCharacter = currentStage != null ? currentStage.getDad() : null;
    var bf:BaseCharacter = currentStage != null ? currentStage.getBoyfriend() : null;

    var dadShouldKeepSinging:Bool = false;
    var bfShouldKeepSinging:Bool = false;
    var dadHasNoteAfterPlayAnimation:Bool = false;
    var bfHasNoteAfterPlayAnimation:Bool = false;

    var dadSingTime:Float = 0;
    var bfSingTime:Float = 0;

    if (dad != null) dadSingTime = dad.singTimeSteps * (conductorInUse.stepLengthMs / Constants.MS_PER_SEC);
    if (bf != null) bfSingTime = bf.singTimeSteps * (conductorInUse.stepLengthMs / Constants.MS_PER_SEC);

    if (notes == null || notes.length > 0 && notes[0].time > position)
    {
      cachedNoteIndex = 0;
    }
    else
    {
      // replay notes
      var latestDadNote:SongNoteData = null;
      var latestBFNote:SongNoteData = null;

      for (note in notes)
      {
        if (note == null) continue;
        if (note.time > position) continue;

        previousNotes[note.data] = note;

        var isPlayer = note.getStrumlineIndex() == 0;
        if (isPlayer)
        {
          if (latestBFNote == null || note.time >= latestBFNote.time) latestBFNote = note;
        }
        else
        {
          if (latestDadNote == null || note.time >= latestDadNote.time) latestDadNote = note;
        }
      }

      if (latestDadNote != null)
      {
        dadHasNoteAfterPlayAnimation = replayDadAnimTime == null || latestDadNote.time > replayDadAnimTime;

        if (dadHasNoteAfterPlayAnimation)
        {
          conductorInUse.update(latestDadNote.time);
          playSingAnimation(latestDadNote);
          if (latestDadNote.length == 0)
          {
            dadShouldKeepSinging = latestDadNote.time + 300 > position;
          }
          else if (latestDadNote.length > 0)
          {
            dadShouldKeepSinging = latestDadNote.time + latestDadNote.length > position;
          }
        }
      }

      if (latestBFNote != null)
      {
        bfHasNoteAfterPlayAnimation = replayBfAnimTime == null || latestBFNote.time > replayBfAnimTime;

        if (bfHasNoteAfterPlayAnimation)
        {
          conductorInUse.update(latestBFNote.time);
          playSingAnimation(latestBFNote);
          if (latestBFNote.length == 0)
          {
            bfShouldKeepSinging = latestBFNote.time + 300 > position;
          }
          else if (latestBFNote.length > 0)
          {
            bfShouldKeepSinging = latestBFNote.time + latestBFNote.length > position;
          }
        }
      }

      if (latestDadNote != null && latestBFNote != null)
      {
        var latestNote = latestDadNote.time > latestBFNote.time ? latestDadNote : latestBFNote;
        cachedNoteIndex = notes.indexOf(latestNote);
      }
      else if (latestDadNote != null)
      {
        cachedNoteIndex = notes.indexOf(latestDadNote);
      }
      else if (latestBFNote != null)
      {
        cachedNoteIndex = notes.indexOf(latestBFNote);
      }
    }

    var dadInPlayAnimationWindow:Bool = replayDadAnimTime != null && position <= replayDadAnimWindowEnd && !dadHasNoteAfterPlayAnimation;
    var bfInPlayAnimationWindow:Bool = replayBfAnimTime != null && position <= replayBfAnimWindowEnd && !bfHasNoteAfterPlayAnimation;

    if (!dadShouldKeepSinging && dad != null && !dadInPlayAnimationWindow && dad.danceEvery > 0)
    {
      if (!StringTools.startsWith(dad.animation.curAnim.name, 'idle')) dad.dance(true);
    }
    if (!bfShouldKeepSinging && bf != null && !bfInPlayAnimationWindow && bf.danceEvery > 0)
    {
      if (!StringTools.startsWith(bf.animation.curAnim.name, 'idle')) bf.dance(true);
    }

    noEvents = false;

    conductorInUse.update(position);

    if (doSongEvents) customEvents.update(position, dispatchReplayedCustomEvent, true, false);

    seekEventAnimations(position);

    for (sound in FlxG.sound.list.members)
    {
      if (sound != null && sound.playing && !soundsBeforeReplay.contains(sound)) sound.stop();
    }
    FunkinSound.suppressOneShots = false;
    stageSpritesCache = null;

    if (dad != null) dad.animation.update(0);
    if (bf != null) bf.animation.update(0);

    cameraRect.replayBop();
    cameraRect.update(0);

    previousTime = conductorInUse.songPosition;
    previousNoteTime = position;
    replayPosition = position;
  }

  // ui function bindings

  @:bind(menubarItemNewChart, MouseEvent.CLICK)
  function onMenubarNewChart(_)
  {
    this.openWelcomeDialog(true);
  }

  @:bind(menubarItemOpen, MouseEvent.CLICK)
  function onMenubarOpen(_)
  {
    var uploadDialog = new UploadChartDialog(this);
    uploadDialog.showDialog();
  }

  function onMenubarOpenRecent(_event:MouseEvent, chartPath:String)
  {
    try
    {
      this.loadSongFromFNFCPath(chartPath);
    }
    catch (e)
    {
      this.error('Failure', 'Failed to load chart (${chartPath})');
    }
  }

  @:bind(menubarItemSave, MouseEvent.CLICK)
  function onMenubarSave(event:MouseEvent)
  {
    if (currentWorkingFilePath != null)
    {
      this.exportCurrentChartToFNFC(true, currentWorkingFilePath, function(path:String)
      {
        notifyChange('Chart Save', 'This chart has been saved to ${path}');
      }, function()
      {
        // Failed to save backup?
      });
    }
    else
    {
      this.onMenubarSaveAs(event);
    }
  }

  @:bind(menubarItemSaveAs, MouseEvent.CLICK)
  function onMenubarSaveAs(_)
  {
    this.exportCurrentChartToFNFC(false, null, function(path:String)
    {
      notifyChange('Chart Save', 'This chart has been saved to ${path}');
      currentWorkingFilePath = path;
    }, function()
    {
      // Failed to save backup?
    });
  }

  @:bind(menubarItemExportChartAsFolder, MouseEvent.CLICK)
  function onMenubarExportChartAsFolder(_)
  {
    this.exportCurrentChartToFolder((path:String) ->
    {
      notifyChange('Exported Chart', 'Chart exported successfully to ${path}');
    }, () -> {
        // Cancelled
    });
  }

  @:bind(menubarItemExit, MouseEvent.CLICK)
  function onMenubarExit(_)
  {
    if (!saved)
    {
      if (exitConfirmDialog == null)
      {
        exitConfirmDialog = Dialogs.messageBox(
          'You are about to leave the editor without saving.\n\nAre you sure? ',
          'Leave Editor',
          MessageBoxType.TYPE_YESNO,
          true,
          function(btn:DialogButton)
          {
            exitConfirmDialog = null;
            if (btn == DialogButton.YES)
            {
              // Write a backup, and remember we have one for next time.
              saveBackup();

              Transition.switchState(() -> new MainMenuState(), {
                assetQuery: MainMenuState.queryAssets,
                transition: BlackScreen(None, None)
              });
            }
          }
        );
      }

      return;
    }
    else
    {
      // No need to show confirmation, just exit immediately.
      Transition.switchState(() -> new MainMenuState(), {
        assetQuery: MainMenuState.queryAssets,
        transition: BlackScreen(None, None)
      });
    }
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

  @:nullSafety(Off)
  function destroyHaxeUIComponents():Void
  {
    this.clearNotifications();

    // Force dispose existing dialogs.
    if (aboutDialog != null) aboutDialog.disposeComponent();
    if (exitConfirmDialog != null) exitConfirmDialog.disposeComponent();
    if (userGuideDialog != null) userGuideDialog.disposeComponent();
    if (deleteLayerConfirmDialog != null) deleteLayerConfirmDialog.disposeComponent();
    if (autoSortLayersDialog != null) autoSortLayersDialog.disposeComponent();
    if (welcomeDialog != null) welcomeDialog.disposeComponent();
  }

  override public function destroy():Void
  {
    polymod.hscript._internal.Interp.nullSafeAccess = false;
    performCleanup();
    super.destroy();
  }

  /**
   * Called before we exit the editor to perform any necessary cleanup.
   */
  function performCleanup():Void
  {
    criticalFailure = true;

    // Remove reference to stage and remove sprites from it to save memory and prevent crashes.
    if (currentStage != null)
    {
      currentStage.vcamPoint = null;
      ScriptEventDispatcher.callEvent(currentStage, new ScriptEvent(DESTROY, false));
      remove(currentStage);
      currentStage.kill();
      currentStage = null;
    }

    funkin.play.GameOverSubState.reset();
    funkin.play.PauseSubState.reset();
    funkin.play.Countdown.reset();

    destroyHaxeUIComponents();

    writePreferences(!saved);
    resetWindowTitle();

    WindowUtil.windowExit.remove(windowClose);
    CrashHandler.errorSignal.remove(autosavePerCrash);
    CrashHandler.criticalErrorSignal.remove(autosavePerCrash);

    Screen.instance.unregisterEvent(KeyboardEvent.KEY_DOWN, onScreenKeyDown);

    Cursor.hide();
    FlxG?.sound?.music?.stop();

    restoreScaleMode();

    chart.savedChanged.remove(onChartSavedChanged);
    chart.workingFileChanged.remove(onChartWorkingFileChanged);
    chart.recentsChanged.remove(onChartRecentsChanged);

    CameraEditorPropertiesPanelHandler.cleanup();
    CameraEditorState.instance = null;
  }

  function updateUndoRedoMenuItems():Void
  {
    if (undoHistory.length == 0)
    {
      menubarItemUndo.disabled = true;
      menubarItemUndo.text = 'Undo';
    }
    else
    {
      menubarItemUndo.disabled = false;
      menubarItemUndo.text = 'Undo ${undoHistory[undoHistory.length - 1].toString()}';
    }

    if (redoHistory.length == 0)
    {
      menubarItemRedo.disabled = true;
      menubarItemRedo.text = 'Redo';
    }
    else
    {
      menubarItemRedo.disabled = false;
      menubarItemRedo.text = 'Redo ${redoHistory[redoHistory.length - 1].toString()}';
    }
  }

  function onScreenKeyDown(event:KeyboardEvent):Void
  {
    if (isHaxeUIFocused)
    {
      if (event.ctrlKey && !event.altKey)
      {
        if (event.keyCode == FlxKey.Z && !event.shiftKey)
        {
          if (!funkin.util.HaxeUITextHistory.undo()) this.undoLastCommand();
        }
        else if (event.keyCode == FlxKey.Y || (event.keyCode == FlxKey.Z && event.shiftKey))
        {
          if (!funkin.util.HaxeUITextHistory.redo()) this.redoLastCommand();
        }
      }
      return;
    }

    // @formatter:off

    // see: https://haxe.org/manual/lf-pattern-matching-tuples.html
    // for how this multiple pattern matching works
    switch ([ event.keyCode, event.ctrlKey, event.altKey, event.shiftKey, hasSelection])
    {
      // File menu
      case [FlxKey.N, true, false, false, _]: // ctrl + n -> new chart
        onMenubarNewChart(null);
      case [FlxKey.O, true, false, false, _]: // ctrl + o -> open
        onMenubarOpen(null);
      case [FlxKey.S, true, false, false, _]: // ctrl + s -> save
        onMenubarSave(null);
      case [FlxKey.S, true, false, true, _]: // ctrl + shift + s -> save as
        onMenubarSaveAs(null);
      case [FlxKey.Q, true, false, false, _]: // ctrl + q -> exit
        onMenubarExit(null);

      // View menu
      case [FlxKey.R, true, false, false, _]: // ctrl + r -> reset camera scroll
        onResetCameraScroll(null);
      case [FlxKey.G, true, false, false, _]: // ctrl + g -> reset camera zoom
        onResetCameraZoom(null);

      // Playback menu
      case [FlxKey.SPACE, false, false, false, _]: // space -> play/pause
        onPlayPause(null);
      case [FlxKey.HOME, false, false, false, _]: // home -> jump to beginning
        onStopPlayback(null);

      case [FlxKey.COMMA, false, false, false, _] if (currentSongChartData != null):
        var eventData = new SongEventData(0, 'FocusCamera', 1);

        eventData.time = timeline.snapMs(Conductor.instance.songPosition);

        var cmd = new AddEventCommand(eventData);
        this.performCommand(cmd);
        selectedSongEvent = eventData;

      case [FlxKey.PERIOD, false, false, false, _] if (currentSongChartData != null):
        var eventData = new SongEventData(0, 'FocusCamera', 0);

        eventData.time = timeline.snapMs(Conductor.instance.songPosition);

        var cmd = new AddEventCommand(eventData);
        this.performCommand(cmd);
        selectedSongEvent = eventData;

      // Edit menu
      case [FlxKey.Z, true, false, false, _]: // ctrl + z -> undo
        this.undoLastCommand();
      case [FlxKey.Y, true, false, false, _] | [FlxKey.Z, true, false, true, _]: // ctrl + y or ctrl + shift + z -> redo
        this.redoLastCommand();

      case [FlxKey.A, true, false, false, _] if (currentSongChartData != null): // ctrl + a -> select all timeline events
        selectedSongEvents = currentSongChartData.events.filter(e -> funkin.ui.haxeui.components.editors.timeline.TimelineUtil.isTimelineEvent(e.eventKind));

      case [FlxKey.C, true, false, false, true]: // ctrl + c -> copy
        SongDataUtils.writeItemsToClipboard({
          notes: [],
          events: selectedSongEvents.copy()
        });
        hasClipboardEvent = true;

        var plural = selectedSongEvents.length != 1 ? 'events' : 'event';
        showToast('Copied ${selectedSongEvents.length} $plural');
      case [FlxKey.X, true, false, false, true]: // ctrl + x -> cut
        SongDataUtils.writeItemsToClipboard({
          notes: [],
          events: selectedSongEvents.copy()
        });
        hasClipboardEvent = true;
        var removeCmds:Array<CameraEditorCommand> = [for (ev in selectedSongEvents) new RemoveEventCommand(ev)];
        this.performCommand(new CompoundCommand(removeCmds, 'Cut ${removeCmds.length} Events', []));
      case [FlxKey.V, true, false, false, _] if (hasClipboardEvent): // ctrl + v -> paste at playhead
        this.performCommand(new PasteEventsCommand(pastePositionMs()));
      case [FlxKey.D, true, false, false, true]: // ctrl + d -> duplicate selection at playhead
        duplicateSelection();

      case [FlxKey.DELETE, _, _, _, true] | [FlxKey.BACKSPACE, _, _, _, true]: // delete/backspace (with a note selected) -> delete selected notes
        var removeCmds:Array<CameraEditorCommand> = [for (ev in selectedSongEvents) new RemoveEventCommand(ev)];
        this.performCommand(new CompoundCommand(removeCmds, 'Delete ${removeCmds.length} Events', []));

      // Timeline
      case [FlxKey.LBRACKET, false, false, false, _]: // [ -> decrease grid size
        timeline.stepSnap(-1);
      case [FlxKey.RBRACKET, false, false, false, _]: // ] -> increase grid size
        timeline.stepSnap(1);
      case [FlxKey.LEFT, false, false, true, true]: // shift + arrow (with a selection) -> nudge a grid step or a layer
        timeline.viewport.nudgeSelection(-1, 0);
      case [FlxKey.RIGHT, false, false, true, true]:
        timeline.viewport.nudgeSelection(1, 0);
      case [FlxKey.UP, false, false, true, true]:
        timeline.viewport.nudgeSelection(0, -1);
      case [FlxKey.DOWN, false, false, true, true]:
        timeline.viewport.nudgeSelection(0, 1);
      case [FlxKey.LEFT, false, false, false, _]: // arrows -> step the song a beat, shift steps four
        seekByBeats(-1);
      case [FlxKey.RIGHT, false, false, false, _]:
        seekByBeats(1);
      case [FlxKey.LEFT, false, false, true, _]:
        seekByBeats(-4);
      case [FlxKey.RIGHT, false, false, true, _]:
        seekByBeats(4);
      case [FlxKey.ESCAPE, false, false, false, true]: // escape -> clear the selection
        selectedSongEvents = [];

      // User Guide
      case [FlxKey.F1, false, false, false, _]: // F1 -> open user guide
        onUserGuide(null);
      default:
        // unbound/do nothing
    }

    // @formatter:on
  }

  /**
   * Moves the playhead by whole beats, kept inside the song.
   */
  function seekByBeats(beats:Float):Void
  {
    if (currentInstrumental == null) return;

    var target:Float = conductorInUse.songPosition + beats * conductorInUse.beatLengthMs;
    if (target < 0) target = 0;
    if (target > currentInstrumental.length) target = currentInstrumental.length;

    setTimePosition(target);
  }

  /**
   * Where a paste lands: the playhead, on the grid, inside the song.
   */
  function pastePositionMs():Float
  {
    var pasteMs:Float = timeline.snapMs(Conductor.instance.songPosition);

    if (pasteMs < 0) pasteMs = 0;
    if (pasteMs > timeline.viewport.songLengthMs) pasteMs = timeline.viewport.songLengthMs;

    return pasteMs;
  }

  /**
   * Shows a toasty notification above the timeline.
   * @param message The text to show.
   */
  public function showToast(message:String):Void
  {
    if (toastText == null) return;
    toastTween?.cancel();
    toastText.text = message;
    toastText.x = FlxG.width - toastText.width - 10;
    toastText.y = timeline.screenTop - toastText.height - 4;
    toastText.alpha = 1;
    toastTween = FlxTween.tween(toastText, {
      alpha: 0
    }, 0.4, {
      startDelay: 1.2
    });
  }

  /**
   * Copies the selection and pastes it at the playhead in one go.
   */
  function duplicateSelection():Void
  {
    if (!hasSelection) return;

    SongDataUtils.writeItemsToClipboard({
      notes: [],
      events: selectedSongEvents.copy()
    });
    hasClipboardEvent = true;

    CameraEditorCommandHandler.performCommand(this, new PasteEventsCommand(pastePositionMs()));
  }

  @:bind(menubarItemPlayPause, MouseEvent.CLICK)
  function onPlayPause(_)
  {
    togglePlayback();
  }

  @:bind(menubarItemResetPlayback, MouseEvent.CLICK)
  function onStopPlayback(_)
  {
    var playing:Bool = currentInstrumental != null && currentInstrumental.playing;
    togglePlayback(true);
    invalidateCameraReplay();
    cachedEventIndex = 0;
    cachedNoteIndex = 0;
    previousNotes = [
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null
    ];
    setTimePosition(0);
    resetScrollPosition();
    if (playing) togglePlayback();
  }

  @:bind(menubarItemResetCameraScroll, MouseEvent.CLICK)
  function onResetCameraScroll(_)
  {
    var offset:FlxPoint = computeViewportCenterOffset();

    goToPoint.x = offset.x;
    goToPoint.y = offset.y;

    if (!isCameraRelative)
    {
      goToPoint.x += cameraRect.vcamPoint.x;
      goToPoint.y += cameraRect.vcamPoint.y;
    }

    FlxG.camera.scroll.x = 0;
    FlxG.camera.scroll.y = 0;

    offset.put();
  }

  @:bind(menubarItemResetCameraZoom, MouseEvent.CLICK)
  function onResetCameraZoom(_)
  {
    var fitZoom:Float = computeViewportFitZoom();
    pivotZoomOnViewport(() ->
    {
      if (isCameraRelative)
      {
        relativeZoom = fitZoom;
      }
      else
      {
        FlxG.camera.zoom = fitZoom;
      }
    });
  }

  static final VIEWPORT_FIT_MARGIN:Float = 0.95;

  function computeViewportFitZoom():Float
  {
    if (mainView == null || mainView.width <= 0 || mainView.height <= 0) return defaultStageZoom * 0.8;

    var fitW:Float = (mainView.width * VIEWPORT_FIT_MARGIN) * defaultStageZoom / gameplayWidth;
    var fitH:Float = (mainView.height * VIEWPORT_FIT_MARGIN) * defaultStageZoom / gameplayHeight;
    return Math.min(fitW, fitH);
  }

  function computeViewportCenterOffset():FlxPoint
  {
    // The fit camera to viewport logic does something similar to this just a bit more robust to what it actually aims for
    // So there's no need to have both together
    if (fitCameraToViewport) return FlxPoint.get(0, 0);

    if (mainView == null || mainView.width <= 0 || mainView.height <= 0) return FlxPoint.get(0, 0);

    var dx:Float = (FlxG.width / 2) - (mainView.screenLeft + mainView.width / 2);
    var dy:Float = (FlxG.height / 2) - (mainView.screenTop + mainView.height / 2);

    var zoom:Float = isCameraRelative ? (cameraRect.zoom * relativeZoom) : FlxG.camera.zoom;
    if (zoom <= 0) zoom = 1.0;
    return FlxPoint.get(dx / zoom, dy / zoom);
  }

  function pivotZoomOnViewport(mutateZoom:Void->Void):Void
  {
    var oldOffset:FlxPoint = computeViewportCenterOffset();
    goToPoint.x -= oldOffset.x;
    goToPoint.y -= oldOffset.y;
    oldOffset.put();

    mutateZoom();

    var newOffset:FlxPoint = computeViewportCenterOffset();
    goToPoint.x += newOffset.x;
    goToPoint.y += newOffset.y;
    newOffset.put();
  }

  @:bind(menubarItemAutoGen, MouseEvent.CLICK)
  function onMenubarAutoGen(_)
  {
    var autoGenDialog = new AutoGenDialog(this);
    autoGenDialog.showDialog();
  }

  @:bind(menubarItemAutoSortByType, MouseEvent.CLICK)
  function onMenubarAutoSortByType(_)
  {
    performAutoSortLayersByType();
  }

  function onViewportZoom(e:CameraViewportEvent):Void
  {
    var scaledDelta:Float = e.zoomDelta * 10.0;
    var rawScale:Float = Math.exp(scaledDelta / 100.0);
    rawScale = Math.min(1.25, Math.max(0.75, rawScale));

    pivotZoomOnViewport(() ->
    {
      if (isCameraRelative)
      {
        relativeZoom *= rawScale;
        if (relativeZoom < 0.1) relativeZoom = 0.1;
        if (relativeZoom > 10.0) relativeZoom = 10.0;
      }
      else
      {
        FlxG.camera.zoom *= rawScale;
        if (FlxG.camera.zoom < 0.1) FlxG.camera.zoom = 0.1;
        if (FlxG.camera.zoom > 10.0) FlxG.camera.zoom = 10.0;
      }
    });
  }

  function onViewportPanStart(_:CameraViewportEvent):Void
  {
    MouseUtil.mouseCamDrag(goToPoint, true, true);
  }

  function onViewportPan(_:CameraViewportEvent):Void
  {
    MouseUtil.mouseCamDrag(goToPoint, false, true);
  }

  function onViewportGesturePan(e:CameraViewportEvent):Void
  {
    var zoom:Float = FlxG.camera.zoom;
    if (zoom <= 0) zoom = 1;
    goToPoint.x -= e.panDeltaX / zoom;
    goToPoint.y -= e.panDeltaY / zoom;
  }

  @:bind(menubarItemUserGuide, MouseEvent.CLICK)
  function onUserGuide(_)
  {
    if (userGuideDialog != null) return;

    userGuideDialog = new UserGuideDialog();
    userGuideDialog.showDialog();

    userGuideDialog.onDialogClosed = (_) -> userGuideDialog = null;
  }

  @:bind(menubarItemGoToBackupsFolder, MouseEvent.CLICK)
  function onOpenBackupsFolder(_)
  {
    #if sys
    var absoluteBackupsPath:String = haxe.io.Path.join([Sys.getCwd(), BACKUPS_PATH]);
    FileUtil.openFolder(absoluteBackupsPath);
    #end
  }

  @:bind(menubarItemPreferences, MouseEvent.CLICK)
  function onPreferences(_)
  {
    if (preferencesDialog != null) return;

    preferencesDialog = new PreferencesDialog(this);
    preferencesDialog.showDialog(false);

    preferencesDialog.onDialogClosed = (_) -> preferencesDialog = null;
  }

  /**
   * Sets the song's volumes from the preferences.
   */
  public function applyAudioVolumes():Void
  {
    if (currentInstrumental != null) currentInstrumental.volume = instrumentalVolume;
    for (vocal in currentVocals) vocal.volume = playerVocals.contains(vocal) ? playerVocalVolume : opponentVocalVolume;
  }

  function restoreScaleMode():Void
  {
    FlxG.signals.preStateSwitch.remove(restoreScaleMode);
    ChartEditorScaleMode.restore();
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (criticalFailure || camHUD == null) return;

    camHUD.setSize(FlxG.width, FlxG.height);
    if (root != null)
    {
      root.width = Screen.instance.width;
      root.height = Screen.instance.height;
    }
    applyCameraViewportScale();
    relayoutDialogs();
    preferencesDialog?.refreshUIScaleLabel();
  }

  function relayoutDialogs():Void
  {
    var ratioX:Float = FlxG.width / dialogLayoutSize.x;
    var ratioY:Float = FlxG.height / dialogLayoutSize.y;
    dialogLayoutSize.set(FlxG.width, FlxG.height);
    if (ratioX == 1 && ratioY == 1) return;

    for (component in Screen.instance.rootComponents)
    {
      if (!(component is Dialog)) continue;
      var dialog:Dialog = cast component;
      var centerX:Float = (dialog.left + dialog.width / 2) * ratioX;
      var centerY:Float = (dialog.top + dialog.height / 2) * ratioY;
      var maxLeft:Float = Math.max(0, FlxG.width - dialog.width);
      var maxTop:Float = Math.max(menubar.height, FlxG.height - dialog.height);
      dialog.left = FlxMath.bound(centerX - dialog.width / 2, 0, maxLeft);
      dialog.top = FlxMath.bound(centerY - dialog.height / 2, menubar.height, maxTop);
    }
  }

  @:bind(menubarItemAbout, MouseEvent.CLICK)
  function onAbout(_)
  {
    aboutDialog = new AboutDialog();
    aboutDialog.showDialog();

    aboutDialog.onDialogClosed = (_) -> aboutDialog = null;
  }

  @:bind(menubarItemChartEditor, MouseEvent.CLICK)
  function onMoveToChartEditor(_)
  {
    tryMoveToChartEditor();
  }

  function tryMoveToChartEditor(hasSaved:Bool = false):Void
  {
    if (!hasSaved)
    {
      if (currentWorkingFilePath != null)
      {
        this.exportCurrentChartToFNFC(true, currentWorkingFilePath, function(path:String)
        {
          notifyChange('Chart Save', 'This chart has been saved to ${path}');
          tryMoveToChartEditor(true);
        }, function()
        {
          // Failed to save
          notifyChange("Can't Move To Camera Editor", 'Camera Editor can only be accessed when the current chart has been saved to a file.', true);
        });
      }
      else
      {
        this.exportCurrentChartToFNFC(false, null, function(path:String)
        {
          notifyChange('Chart Save', 'This chart has been saved to ${path}');
          currentWorkingFilePath = path;
          tryMoveToChartEditor(true);
        }, function()
        {
          // Failed to save
          notifyChange("Can't Move To Camera Editor", 'Camera Editor can only be accessed when the current chart has been saved to a file.', true);
        });
      }
    }
    else
    {
      if (currentWorkingFilePath == null)
      {
        notifyChange("Can't Move To Camera Editor", 'Camera Editor can only be accessed when the current chart has been saved to a file.', true);
        return;
      }

      var startTimestamp:Float = timeline.songPosition;

      @:nullSafety(Off)
      {
        final f = FocusManager.instance.focus;
        if (f != null) f.focus = false;
      }

      var chartEditorParams = {
        loadFromPath: this.currentWorkingFilePath,
        targetSongDifficulty: this.currentDifficulty,
        targetSongVariation: this.currentVariation,
        targetSongPosition: startTimestamp,
      };

      Transition.switchState(() -> new ChartEditorState(chartEditorParams), {
        assetQuery: ChartEditorState.queryAssets.bind(_, chartEditorParams),
        transition: BlackScreen(None, Fade(South))
      });
    }
  }

  /**
   * Builds and opens a dialog letting the user create a new chart, open a recent chart, or load from a template.
   * @param state The current camera editor state.
   * @param closable Whether the dialog can be closed by the user.
   * @return The dialog that was opened.
   */
  function openWelcomeDialog(closable:Bool = false):WelcomeDialog
  {
    if (this.welcomeDialog != null) return this.welcomeDialog;

    pauseAudioPlayback();

    final MODAL:Bool = true;

    var dialog:WelcomeDialog = new WelcomeDialog(this, closable);

    dialog.zIndex = 1_000;

    dialog.showDialog(MODAL);

    this.welcomeDialog = dialog;
    dialog.onDialogClosed = (_) -> this.welcomeDialog = null;

    return dialog;
  }

  function openBackupAvailableDialog(?welcomeDialog:WelcomeDialog):BackupAvailableDialog
  {
    final MODAL:Bool = true;

    var dialog = new BackupAvailableDialog(this, welcomeDialog);

    dialog.zIndex = 2_000;

    dialog.showDialog(MODAL);

    return dialog;
  }
}

/**
 * Parameters to initialize the Camera Editor with.
 * Most of these are optional.
 */
typedef CameraEditorParams =
{
  // CHART LOADING

  /**
   * If non-null, load an existing song directly from a file path.
   */
  var ?loadFromPath:String;

  /**
   * If non-null, load an existing song directly from the game's assets.
   */
  var ?loadFromTemplate:String;

  /**
   * If non-null, load from existing FNFCData.
   */
  var ?loadFromFNFCData:FNFCData;

  // STARTING POSITION

  /**
   * If non-null, load this difficulty immediately instead of the default difficulty.
   */
  var ?targetSongDifficulty:String;

  /**
   * If non-null, load this variation immediately instead of the default variation.
   */
  var ?targetSongVariation:String;

  /**
   * If non-null, load into the editor with the cursor directly at the given song position,
   * instead of at the start of the song.
   */
  var ?targetSongPosition:Float;
};

#end

/**
 * Available themes for the camera editor state.
 */
enum abstract CameraEditorTheme(String)
{
  /**
   * The default theme for the camera editor.
   */
  public var Light;

  /**
   * A theme which introduces camera editor colors.
   */
  public var Dark;
}
