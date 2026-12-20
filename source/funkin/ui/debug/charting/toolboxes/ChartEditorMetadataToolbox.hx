package funkin.ui.debug.charting.toolboxes;

#if FEATURE_CHART_EDITOR
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.data.freeplay.album.AlbumRegistry;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.song.importer.ChartManifestData;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongOffsets;
import flixel.input.keyboard.FlxKey;
import funkin.ui.debug.charting.handlers.ui.ChartEditorToolboxHandler;
import funkin.data.stage.StageRegistry;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.data.stickers.StickerRegistry;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.play.stage.Stage;
import funkin.ui.debug.charting.commands.song.SetAudioOffsetCommand;
import funkin.ui.debug.charting.commands.song.SetFreeplayPreviewCommand;
import funkin.ui.debug.charting.util.ChartEditorDropdowns;
import funkin.ui.freeplay.Album;
import funkin.ui.transition.stickers.StickerPack;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.Slider;
import haxe.ui.components.TextField;
import haxe.ui.containers.Frame;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.events.UIEvent;

using Lambda;

/**
 * The toolbox which allows modifying information like Song Title, Scroll Speed, and Characters/Stages.
 */
// @:nullSafety // TODO: Fix null safety when used with HaxeUI build macros.
@:access(funkin.ui.debug.charting.ChartEditorState)
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/chart-editor/toolboxes/metadata.xml'))
class ChartEditorMetadataToolbox extends ChartEditorBaseToolbox
{
  var inputSongId:TextField;
  var inputSongName:TextField;
  var inputSongArtist:TextField;
  var inputSongCharter:TextField;
  var inputStage:DropDown;
  var inputNoteStyle:DropDown;
  var inputAlbum:DropDown;
  var inputStickerPack:DropDown;
  var buttonCharacterPlayer:Button;
  var buttonCharacterGirlfriend:Button;
  var buttonCharacterOpponent:Button;
  var inputAudioOffset:NumberStepper;
  var inputPreviewStart:NumberStepper;
  var inputPreviewLength:NumberStepper;
  var buttonPreviewToSelection:Button;
  var buttonViewPreview:Button;

  /**
   * Set while the audio steppers are being filled in, so that doesn't count as an edit.
   */
  var refreshingAudio:Bool = false;

  var frameVariation:Frame;
  var altInstrumentalRows:VBox;

  static final ALT_HEADER_STYLE:String = 'padding: 4px; padding-top: 8px; background-opacity: 0; border-bottom: 1px solid #555555;';
  static final ALT_HEADER_STYLE_OFF:String = 'padding: 4px; padding-top: 8px; background-opacity: 0;';
  static final ALT_ROW_STYLE:String = 'padding: 4px; padding-left: 18px; background-opacity: 0;';

  /**
   * What the alt instrumental rows were last built from, so they only rebuild when it changes.
   */
  var lastAltSignature:Null<String> = null;

  public function new(chartEditorState2:ChartEditorState)
  {
    super(chartEditorState2);

    initialize();

    this.onDialogClosed = onClose;
  }

  function onClose(event:UIEvent)
  {
    exitAltInstrumentalPreview(chartEditorState);
    chartEditorState.menubarItemToggleToolboxMetadata.selected = false;
  }

  /**
   * Called when any value in the toolbox changes.
   */
  function onValueChanged():Void
  {
    chartEditorState.saveDataDirty = true;
  }

  function initialize():Void
  {
    // Starting position.
    // TODO: Save and load this.

    inputSongId.onChange = function(event:UIEvent)
    {
      var valid:Bool = event.target.text != null && event.target.text != '' && !ChartManifestData.INVALID_ID_REGEX.match(event.target.text);

      if (valid)
      {
        inputSongId.removeClass('invalid-value');
        chartEditorState.songManifestData.songId = event.target.text;
        onValueChanged();
      }
      else
      {
        chartEditorState._songManifestData = null;
      }
    };

    inputSongName.onChange = function(event:UIEvent)
    {
      var valid:Bool = event.target.text != null && event.target.text != '';

      if (valid)
      {
        inputSongName.removeClass('invalid-value');
        chartEditorState.currentSongMetadata.songName = event.target.text;
        onValueChanged();
      }
      else
      {
        chartEditorState.currentSongMetadata.songName = '';
      }
    };

    inputSongArtist.onChange = function(event:UIEvent)
    {
      var valid:Bool = event.target.text != null && event.target.text != '';

      if (valid)
      {
        inputSongArtist.removeClass('invalid-value');
        chartEditorState.currentSongMetadata.artist = event.target.text;
        onValueChanged();
      }
      else
      {
        chartEditorState.currentSongMetadata.artist = '';
      }
    };

    inputSongCharter.onChange = function(event:UIEvent)
    {
      var valid:Bool = event.target.text != null && event.target.text != '';

      if (valid)
      {
        inputSongCharter.removeClass('invalid-value');
        chartEditorState.currentSongMetadata.charter = event.target.text;
        onValueChanged();
      }
      else
      {
        chartEditorState.currentSongMetadata.charter = null;
        onValueChanged();
      }
    };

    inputStage.onChange = function(event:UIEvent)
    {
      var valid:Bool = event.data != null && event.data.id != null;

      if (valid)
      {
        chartEditorState.currentSongMetadata.playData.stage = event.data.id;
        onValueChanged();
      }
    };
    var startingValueStage = ChartEditorDropdowns.populateDropdownWithStages(inputStage, chartEditorState.currentSongMetadata.playData.stage);
    inputStage.value = startingValueStage;

    inputNoteStyle.onChange = function(event:UIEvent)
    {
      var valid:Bool = event.data != null && event.data.id != null;

      if (valid)
      {
        chartEditorState.currentSongNoteStyle = event.data.id;
        onValueChanged();
      }
    };
    var startingValueNoteStyle = ChartEditorDropdowns.populateDropdownWithNoteStyles(inputNoteStyle, chartEditorState.currentSongMetadata.playData.noteStyle);
    inputNoteStyle.value = startingValueNoteStyle;

    inputAlbum.onChange = (event:UIEvent) ->
    {
      var valid:Bool = event.data != null && event.data.id != null;

      if (valid)
      {
        chartEditorState.currentSongAlbum = event.data.id;
        onValueChanged();
      }
    }
    var startingValueAlbum = ChartEditorDropdowns.populateDropdownWithAlbums(inputAlbum, chartEditorState.currentSongMetadata.playData?.album);
    inputAlbum.value = startingValueAlbum;

    inputStickerPack.onChange = (event:UIEvent) ->
    {
      var valid:Bool = event.data != null && event.data.id != null;

      if (valid)
      {
        chartEditorState.currentSongStickerPack = event.data.id;
        onValueChanged();
      }
    }
    var startingValueStickerPack = ChartEditorDropdowns.populateDropdownWithStickerPacks(
      inputStickerPack,
      chartEditorState.currentSongMetadata.playData?.stickerPack
    );
    inputStickerPack.value = startingValueStickerPack;

    inputAudioOffset.onChange = function(event:UIEvent)
    {
      if (refreshingAudio || event.value == null) return;
      var offsetMs:Float = secondsToMs(event.value);
      if (offsetMs == chartEditorState.currentInstrumentalOffset) return;
      chartEditorState.performCommand(new SetAudioOffsetCommand(INSTRUMENTAL, offsetMs));
    };

    inputPreviewStart.onChange = function(event:UIEvent)
    {
      if (refreshingAudio || event.value == null) return;
      var startMs:Float = secondsToMs(event.value);
      if (startMs == chartEditorState.currentSongFreeplayPreviewStart) return;
      var lengthMs:Float = chartEditorState.currentSongFreeplayPreviewEnd - chartEditorState.currentSongFreeplayPreviewStart;
      chartEditorState.performCommand(new SetFreeplayPreviewCommand(startMs, startMs + lengthMs));
    };

    buttonPreviewToSelection.onClick = function(_)
    {
      var start:Null<Float> = chartEditorState.rangeSelectionStartMs;
      var end:Null<Float> = chartEditorState.rangeSelectionEndMs;
      if (start == null || end == null || end <= start)
      {
        chartEditorState.warning('No Selection', 'Press Tab at the start and again at the end of the stretch to use.');
        return;
      }
      // The selection is in chart time, and the preview plays the audio file, which the instrumental offset shifts.
      var offset:Float = chartEditorState.currentInstrumentalOffset;
      var startMs:Float = Math.max(0, Math.round(start - offset));
      var endMs:Float = Math.max(startMs + 1, Math.round(end - offset));
      // Performing the command also clears the selection.
      chartEditorState.performCommand(new SetFreeplayPreviewCommand(startMs, endMs));
    };

    buttonViewPreview.onClick = function(_)
    {
      var offset:Float = chartEditorState.currentInstrumentalOffset;
      var startMs:Float = chartEditorState.currentSongFreeplayPreviewStart + offset;
      chartEditorState.stopAudioPlayback();
      chartEditorState.scrollPositionInMs = startMs;
      chartEditorState.currentScrollEase = chartEditorState.scrollPositionInPixels;
      chartEditorState.moveSongToScrollPosition();

      chartEditorState.rangeSelectionStartMs = startMs;
      chartEditorState.rangeSelectionEndMs = chartEditorState.currentSongFreeplayPreviewEnd + offset;
    };

    inputPreviewLength.onChange = function(event:UIEvent)
    {
      if (refreshingAudio || event.value == null || event.value <= 0) return;
      var endMs:Float = chartEditorState.currentSongFreeplayPreviewStart + secondsToMs(event.value);
      if (endMs == chartEditorState.currentSongFreeplayPreviewEnd) return;
      chartEditorState.performCommand(new SetFreeplayPreviewCommand(null, endMs));
    };

    buttonCharacterOpponent.onClick = function(_)
    {
      chartEditorState.openCharacterDropdown(CharacterType.DAD, false);
    };

    buttonCharacterGirlfriend.onClick = function(_)
    {
      chartEditorState.openCharacterDropdown(CharacterType.GF, false);
    };

    buttonCharacterPlayer.onClick = function(_)
    {
      chartEditorState.openCharacterDropdown(CharacterType.BF, false);
    };

    refresh();
  }

  static function secondsToMs(seconds:Float):Float
  {
    return Math.round(seconds * Constants.MS_PER_SEC);
  }

  static function msToSeconds(ms:Float):Float
  {
    return Math.round(ms) / Constants.MS_PER_SEC;
  }

  /**
   * Set the value of a stepper if it has changed.
   */
  static function setStepper(stepper:NumberStepper, value:Float):Void
  {
    ChartEditorBaseToolbox.setStepperValue(stepper, value);
  }

  var lastCharSignature:Null<String> = null;

  /**
   * Select a dropdown item only when it isn't already selected.
   */
  static function selectIfChanged(dropDown:DropDown, item:
    {id:String, text:String}):Void
  {
    if (dropDown.selectedItem?.id == item.id) return;
    dropDown.value = item;
  }

  override public function refresh():Void
  {
    super.refresh();

    inputSongId.value = chartEditorState.songManifestData.songId;
    inputSongName.value = chartEditorState.currentSongMetadata.songName;
    inputSongArtist.value = chartEditorState.currentSongMetadata.artist;
    inputSongCharter.value = chartEditorState.currentSongMetadata.charter;

    refreshingAudio = true;
    setStepper(inputAudioOffset, msToSeconds(chartEditorState.currentInstrumentalOffset));
    setStepper(inputPreviewStart, msToSeconds(chartEditorState.currentSongFreeplayPreviewStart));
    setStepper(inputPreviewLength, msToSeconds(chartEditorState.currentSongFreeplayPreviewEnd - chartEditorState.currentSongFreeplayPreviewStart));
    refreshingAudio = false;
    frameVariation.text = 'Variation: ${chartEditorState.selectedVariation.toTitleCase()}';
    refreshAltInstrumentals();

    var stageId:String = chartEditorState.currentSongMetadata.playData.stage;
    var stage:Null<Stage> = StageRegistry.instance.fetchEntry(stageId);
    if (inputStage != null)
    {
      selectIfChanged(inputStage, (stage != null) ? {
        id: stage.id,
        text: stage.stageName
      } : {
        id: 'mainStage',
        text: 'Main Stage'
        });
    }

    var noteStyleId:String = chartEditorState.currentSongNoteStyle;
    var noteStyle:Null<NoteStyle> = NoteStyleRegistry.instance.fetchEntry(noteStyleId);
    if (inputNoteStyle != null)
    {
      selectIfChanged(inputNoteStyle, (noteStyle != null) ? {
        id: noteStyle.id,
        text: noteStyle.getName()
      } : {
        id: 'Funkin',
        text: "Funkin'"
        });
    }

    var albumId:String = chartEditorState.currentSongAlbum;
    var album:Null<Album> = AlbumRegistry.instance.fetchEntry(albumId);
    if (inputAlbum != null)
    {
      selectIfChanged(inputAlbum, (album != null) ? {
        id: album.id,
        text: album.getAlbumName()
      } : {
        id: 'volume1',
        text: 'Volume 1'
        });
    }

    var stickerPackId:String = chartEditorState.currentSongMetadata.playData?.stickerPack ?? Constants.DEFAULT_STICKER_PACK;
    var stickerPack:Null<StickerPack> = StickerRegistry.instance.fetchEntry(stickerPackId);
    if (inputStickerPack != null)
    {
      selectIfChanged(inputStickerPack, (stickerPack != null) ? {
        id: stickerPack.id,
        text: stickerPack.getStickerPackName()
      } : {
        id: 'default',
        text: 'Default'
      });
    }

    var LIMIT = 6;

    var characters = chartEditorState.currentSongMetadata.playData.characters;
    var charSignature:String = '${characters.opponent}|${characters.girlfriend}|${characters.player}';

    if (charSignature == lastCharSignature) return;
    lastCharSignature = charSignature;

    var charDataOpponent:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(
      chartEditorState.currentSongMetadata.playData.characters.opponent
    );
    if (charDataOpponent != null)
    {
      var opponentIcon = CharacterRegistry.getCharPixelIconAsset(chartEditorState.currentSongMetadata.playData.characters.opponent);
      buttonCharacterOpponent.icon = opponentIcon != null ? haxe.ui.util.Variant.fromImageData(opponentIcon) : null;
      buttonCharacterOpponent.text = charDataOpponent.name.length > LIMIT ? '${charDataOpponent.name.substr(0, LIMIT)}.' : '${charDataOpponent.name}';
    }
    else
    {
      buttonCharacterOpponent.icon = null;
      buttonCharacterOpponent.text = 'None';
    }

    var charDataGirlfriend:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(
      chartEditorState.currentSongMetadata.playData.characters.girlfriend
    );
    if (charDataGirlfriend != null)
    {
      var girlfriendIcon = CharacterRegistry.getCharPixelIconAsset(chartEditorState.currentSongMetadata.playData.characters.girlfriend);
      buttonCharacterGirlfriend.icon = girlfriendIcon != null ? haxe.ui.util.Variant.fromImageData(girlfriendIcon) : null;
      buttonCharacterGirlfriend.text = charDataGirlfriend.name.length > LIMIT ? '${charDataGirlfriend.name.substr(0, LIMIT)}.' : '${charDataGirlfriend.name}';
    }
    else
    {
      buttonCharacterGirlfriend.icon = null;
      buttonCharacterGirlfriend.text = 'None';
    }

    var charDataPlayer:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(chartEditorState.currentSongMetadata.playData.characters.player);
    if (charDataPlayer != null)
    {
      var playerIcon = CharacterRegistry.getCharPixelIconAsset(chartEditorState.currentSongMetadata.playData.characters.player);
      buttonCharacterPlayer.icon = playerIcon != null ? haxe.ui.util.Variant.fromImageData(playerIcon) : null;
      buttonCharacterPlayer.text = charDataPlayer.name.length > LIMIT ? '${charDataPlayer.name.substr(0, LIMIT)}.' : '${charDataPlayer.name}';
    }
    else
    {
      buttonCharacterPlayer.icon = null;
      buttonCharacterPlayer.text = 'None';
    }
  }

  /**
   * The base variation's metadata, which holds the alt instrumentals.
   */
  function baseMetadata():Null<SongMetadata>
  {
    return chartEditorState.songMetadata.get(Constants.DEFAULT_VARIATION);
  }

  function baseOffsets(metadata:SongMetadata):SongOffsets
  {
    if (metadata.offsets == null) metadata.offsets = new SongOffsets();
    return metadata.offsets;
  }

  /**
   * The variations that can be used as alt instrumentals for the base variation. Erect is never one.
   */
  function altInstrumentalCandidates():Array<String>
  {
    return [
      for (variation in chartEditorState.availableVariations)
        if (variation != 'erect' && variation != Constants.DEFAULT_VARIATION) variation
    ];
  }

  /**
   * Rebuild the alt instrumental tree when the variations or the offsets changed.
   */
  function altSignature():String
  {
    var metadata:Null<SongMetadata> = baseMetadata();
    if (metadata == null) return '';
    var offsets:SongOffsets = baseOffsets(metadata);
    var enabled:Array<String> = metadata.playData.characters.altInstrumentals;
    return [for (id in altInstrumentalCandidates()) '$id:${enabled.contains(id)}:${offsets.getNoteOffsetBeats(id)}'].join(',');
  }

  /**
   * The offset steppers of the alt instrumental tree, keyed by instrumental.
   */
  var altSteppers:Map<String, NumberStepper> = [];

  function refreshAltInstrumentals():Void
  {
    var signature:String = altSignature();
    if (signature == lastAltSignature) return;
    lastAltSignature = signature;

    exitAltInstrumentalPreview(chartEditorState);
    altInstrumentalRows.removeAllComponents();
    altSteppers.clear();

    var metadata:Null<SongMetadata> = baseMetadata();
    var candidates:Array<String> = altInstrumentalCandidates();
    if (metadata == null) return;
    var offsets:SongOffsets = baseOffsets(metadata);

    if (candidates.length == 0)
    {
      var empty:Label = new Label();
      empty.text = 'No other variations to use.';
      empty.styleString = 'color: #888888; padding: 4px;';
      altInstrumentalRows.addComponent(empty);
      return;
    }

    for (id in candidates)
    {
      var header:HBox = new HBox();
      header.percentWidth = 100;
      header.styleString = ALT_HEADER_STYLE;

      var enabled:Bool = metadata.playData.characters.altInstrumentals.contains(id);
      var toggle:CheckBox = new CheckBox();
      toggle.text = id.toUpperCase();
      toggle.styleString = 'font-bold: true; color: #8FB8F0;';
      toggle.selected = enabled;
      toggle.tooltip = 'Whether the ${id.toTitleCase()} instrumental can be picked for the base variation in Freeplay.';
      header.addComponent(toggle);
      altInstrumentalRows.addComponent(header);

      var row:HBox = new HBox();
      row.percentWidth = 100;
      row.styleString = ALT_ROW_STYLE;
      row.hidden = !enabled;
      header.styleString = enabled ? ALT_HEADER_STYLE : ALT_HEADER_STYLE_OFF;

      toggle.onChange = _ ->
      {
        setAltInstrumentalEnabled(id, toggle.selected);
        row.hidden = !toggle.selected;
        header.styleString = toggle.selected ? ALT_HEADER_STYLE : ALT_HEADER_STYLE_OFF;
      };

      var label:Label = new Label();
      label.text = 'Offset (beats):';
      label.verticalAlign = 'center';
      row.addComponent(label);

      var stepper:NumberStepper = new NumberStepper();
      stepper.step = 0.25;
      stepper.precision = 3;
      stepper.min = -999;
      stepper.max = 999;
      stepper.percentWidth = 100;
      stepper.pos = offsets.getNoteOffsetBeats(id);
      stepper.tooltip = 'How many beats later the chart, events and vocals play with this instrumental. Negative plays them earlier.\nEditing it previews the instrumental on the base variation until you do something else.';
      stepper.onChange = event ->
      {
        if (event.value == null) return;
        setAltInstrumentalOffset(id, event.value);
      };
      row.addComponent(stepper);
      altSteppers.set(id, stepper);
      altInstrumentalRows.addComponent(row);
    }
  }

  function setAltInstrumentalEnabled(id:String, value:Bool):Void
  {
    var metadata:Null<SongMetadata> = baseMetadata();
    if (metadata == null) return;
    var enabled:Array<String> = metadata.playData.characters.altInstrumentals;
    if (enabled.contains(id) == value) return;
    if (value) enabled.push(id);
    else
      enabled.remove(id);
    if (!value && chartEditorState.altInstrumentalPreviewId == id) exitAltInstrumentalPreview(chartEditorState);
    lastAltSignature = altSignature();
    onValueChanged();
  }

  function setAltInstrumentalOffset(id:String, beats:Float):Void
  {
    var metadata:Null<SongMetadata> = baseMetadata();
    if (metadata == null) return;
    var offsets:SongOffsets = baseOffsets(metadata);
    if (offsets.getNoteOffsetBeats(id) == beats) return;
    if (beats == 0) offsets.altInstrumentals.remove(id);
    else
      offsets.altInstrumentals.set(id, beats);
    lastAltSignature = altSignature();
    onValueChanged();

    if (chartEditorState.altInstrumentalPreviewId == id) applyAltInstrumentalPreviewOffset(chartEditorState, beats);
    else
      enterAltInstrumentalPreview(id);
  }

  /**
   * Keys that keep the preview open. Typing into the offset box is only allowed while it has focus.
   */
  static final PREVIEW_SEEK_KEYS:Array<FlxKey> = [SPACE, UP, DOWN, W, S, PAGEUP, PAGEDOWN, HOME, END, SHIFT, CONTROL, ALT];

  static final PREVIEW_TYPING_KEYS:Array<FlxKey> = [
    ZERO, ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN, EIGHT, NINE,
    NUMPADZERO, NUMPADONE, NUMPADTWO, NUMPADTHREE, NUMPADFOUR, NUMPADFIVE, NUMPADSIX, NUMPADSEVEN, NUMPADEIGHT, NUMPADNINE,
    MINUS, NUMPADMINUS, PERIOD, NUMPADPERIOD, BACKSPACE, DELETE, LEFT, RIGHT, ENTER
  ];

  /**
   * Stop previewing the alt instrumental when the user clicks or types outside of the stepper, and ignore that input so it doesn't place a note.
   * @return Whether this frame's input was used to leave the preview, so the editor should ignore it.
   */
  public static function handleAltInstrumentalPreview(state:ChartEditorState):Bool
  {
    var toolbox:Null<ChartEditorMetadataToolbox> = cast state.activeToolboxes.get(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT);
    if (toolbox == null || !ChartEditorToolboxHandler.isToolboxOnScreen(toolbox))
    {
      exitAltInstrumentalPreview(state);
      return false;
    }
    return toolbox.updateAltInstrumentalPreview();
  }

  function updateAltInstrumentalPreview():Bool
  {
    var previewId:Null<String> = chartEditorState.altInstrumentalPreviewId;
    if (previewId == null)
    {
      for (id => stepper in altSteppers)
      {
        if (stepper.focus)
        {
          enterAltInstrumentalPreview(id);
          break;
        }
      }
      return false;
    }

    var stepper:Null<NumberStepper> = altSteppers.get(previewId);
    if (stepper == null)
    {
      exitAltInstrumentalPreview(chartEditorState);
      return false;
    }

    if (FlxG.mouse.justPressed || FlxG.mouse.justPressedRight || FlxG.mouse.justPressedMiddle)
    {
      var under:Array<haxe.ui.core.Component> = chartEditorState.solidComponentsUnderCursor();
      if (under.exists(c -> isWithin(c, stepper))) return false;

      // Seeking with the playbar or the note preview keeps the preview, the offset box just stops taking keys.
      var overNotePreview:Bool = chartEditorState.notePreview != null && FlxG.mouse.overlaps(chartEditorState.notePreview) && under.length == 0;
      if (overNotePreview || under.exists(c -> isWithinId(c, 'playbar')))
      {
        ChartEditorToolboxHandler.clearHaxeUIFocus();
        return false;
      }

      stepper.focus = false;
      exitAltInstrumentalPreview(chartEditorState);
      return true;
    }

    var key:FlxKey = FlxG.keys.firstJustPressed();
    if (key != NONE && !PREVIEW_SEEK_KEYS.contains(key) && !(stepper.focus && PREVIEW_TYPING_KEYS.contains(key)))
    {
      stepper.focus = false;
      exitAltInstrumentalPreview(chartEditorState);
      return true;
    }

    return false;
  }

  static function isWithin(component:Null<haxe.ui.core.Component>, target:haxe.ui.core.Component):Bool
  {
    while (component != null)
    {
      if (component == target) return true;
      component = component.parentComponent;
    }
    return false;
  }

  static function isWithinId(component:Null<haxe.ui.core.Component>, id:String):Bool
  {
    while (component != null)
    {
      if (component.id == id) return true;
      component = component.parentComponent;
    }
    return false;
  }

  /**
   * Switch to the base variation, play the alt instrumental with its offset and draw it behind the grid.
   */
  function enterAltInstrumentalPreview(id:String):Void
  {
    var state:ChartEditorState = chartEditorState;
    if (state.altInstrumentalPreviewId == id) return;
    exitAltInstrumentalPreview(state);

    if (!state.audioInstTrackData.exists(id))
    {
      state.warning('No Instrumental', 'The ${id.toTitleCase()} instrumental is not loaded, so it cannot be previewed.');
      return;
    }

    state.stopAudioPlayback(false);
    var scrollMs:Float = state.scrollPositionInMs;
    var playheadMs:Float = state.playheadPositionInMs;
    state.altInstrumentalPreviewRestore = {variation: state.selectedVariation, difficulty: state.selectedDifficulty};

    if (state.selectedVariation != Constants.DEFAULT_VARIATION)
    {
      state.selectedVariation = Constants.DEFAULT_VARIATION;
      if (!state.availableDifficulties.contains(state.selectedDifficulty)) state.selectedDifficulty = state.availableDifficulties[0] ?? Constants.DEFAULT_DIFFICULTY;
    }

    state.altInstrumentalPreviewId = id;
    state.altInstrumentalPreviewShown = {variation: state.selectedVariation, difficulty: state.selectedDifficulty};
    previewBaseLengthMs = state.songLengthInMs;
    state.playInstrumental(id);

    var metadata:Null<SongMetadata> = baseMetadata();
    applyAltInstrumentalPreviewOffset(state, (metadata != null) ? baseOffsets(metadata).getNoteOffsetBeats(id) : 0, scrollMs, playheadMs);
    state.queueWaveformFilterUpdate();
    state.refreshToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT);
  }

  /**
   * Shift the conductor and vocals like the game does for this alt instrumental.
   */
  static var previewBaseLengthMs:Float = 0;

  static function applyAltInstrumentalPreviewOffset(state:ChartEditorState, beats:Float, ?scrollMs:Float, ?playheadMs:Float):Void
  {
    var oldOffsetMs:Float = state.altInstrumentalPreviewOffsetMs;
    var keepScrollMs:Float = scrollMs ?? state.scrollPositionInMs;
    var keepPlayheadMs:Float = playheadMs ?? state.playheadPositionInMs;

    var offsetMs:Float = (beats != 0) ? Conductor.instance.getBeatTimeInMs(beats) : 0.0;
    state.altInstrumentalPreviewOffsetMs = offsetMs;
    state.altInstrumentalPreviewOffsetBeats = beats;
    Conductor.instance.instrumentalOffset = state.currentInstrumentalOffset - offsetMs;
    if (state.audioVocalTrackGroup != null)
    {
      state.audioVocalTrackGroup.playerVoicesOffset = state.currentVocalOffsetPlayer + offsetMs;
      state.audioVocalTrackGroup.opponentVoicesOffset = state.currentVocalOffsetOpponent + offsetMs;
    }
    var previewLengthMs:Float = (state.audioInstTrack?.length ?? 1000.0) + Conductor.instance.instrumentalOffset + offsetMs;
    state.songLengthInMs = Math.max(previewLengthMs, previewBaseLengthMs);
    state.scrollPositionInMs = keepScrollMs + oldOffsetMs - offsetMs;
    state.playheadPositionInMs = keepPlayheadMs;
    state.currentScrollEase = state.scrollPositionInPixels;
    state.waveformsDirty = true;
    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.moveSongToScrollPosition();
  }

  /**
   * Put the editor back the way it was before the preview. Safe to call when not previewing.
   */
  public static function exitAltInstrumentalPreview(state:ChartEditorState):Void
  {
    if (state.altInstrumentalPreviewId == null) return;
    var restore = state.altInstrumentalPreviewRestore;
    var shown = state.altInstrumentalPreviewShown;
    var scrollMs:Float = state.scrollPositionInMs + state.altInstrumentalPreviewOffsetMs;
    var playheadMs:Float = state.playheadPositionInMs;

    state.altInstrumentalPreviewId = null;
    state.altInstrumentalPreviewOffsetMs = 0;
    state.altInstrumentalPreviewOffsetBeats = 0;
    state.altInstrumentalPreviewRestore = null;
    state.altInstrumentalPreviewShown = null;

    state.stopAudioPlayback(false);
    Conductor.instance.instrumentalOffset = state.currentInstrumentalOffset;

    // Only go back if nothing else switched the difficulty during the preview, like clicking one in the Difficulty toolbox.
    var untouched:Bool = shown != null && state.selectedVariation == shown.variation && state.selectedDifficulty == shown.difficulty;
    if (untouched && restore != null && restore.variation != state.selectedVariation)
    {
      state.selectedVariation = restore.variation;
    }
    else
    {
      // Same variation, so the setter would skip reloading the audio.
      state.switchToCurrentInstrumental();
    }
    if (untouched && restore != null) state.selectedDifficulty = restore.difficulty;

    // Loading the audio reset the view, so put it back on the same part of the chart.
    state.scrollPositionInMs = scrollMs;
    state.playheadPositionInMs = playheadMs;
    state.currentScrollEase = state.scrollPositionInPixels;
    state.waveformsDirty = true;
    state.queueWaveformFilterUpdate();
    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.moveSongToScrollPosition();
    state.refreshToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT);
  }

  public static function build(chartEditorState:ChartEditorState):ChartEditorMetadataToolbox
  {
    return new ChartEditorMetadataToolbox(chartEditorState);
  }
}
#end
