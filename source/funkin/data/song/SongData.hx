package funkin.data.song;

import json2object.JsonWriterParams;
import funkin.util.tools.ISerializable;
import funkin.ui.debug.charting.ChartEditorState;
import funkin.data.event.SongEventRegistry;
import funkin.play.event.SongEvent;
import funkin.data.event.SongEventSchema;
import funkin.data.song.SongRegistry;
import thx.semver.Version;
import funkin.util.tools.ICloneable;
import funkin.play.notes.notekind.NoteKind;
import funkin.play.notes.notekind.NoteKindManager;

/**
 * Data containing information about a song.
 * It should contain all the data needed to display a song in the Freeplay menu, or to load the assets required to play its chart.
 * Data which is only necessary in-game should be stored in the SongChartData.
 */
@:nullSafety
class SongMetadata implements ICloneable<SongMetadata> implements ISerializable
{
  /**
   * A semantic versioning string for the song data format.
   *
   */
  @:jcustomparse(funkin.data.DataParse.semverVersion) @:jcustomwrite(funkin.data.DataWrite.semverVersion)
  public var version:Version;

  @:default("Unknown")
  public var songName:String;
  @:default("Unknown")
  public var artist:String;
  @:optional
  public var charter:Null<String> = null;
  @:optional @:default(96)
  public var divisions:Null<Int>; // Optional field
  @:optional @:default(false)
  public var looped:Bool;

  /**
   * Instrumental and vocal offsets.
   * Defaults to an empty SongOffsets object.
   */
  @:optional
  public var offsets:Null<SongOffsets>;

  /**
   * Data relating to the song's gameplay.
   */
  public var playData:SongPlayData;

  public var generatedBy:String;
  @:optional @:default(funkin.data.song.SongData.SongTimeFormat.MILLISECONDS)
  public var timeFormat:SongTimeFormat;
  public var timeChanges:Array<SongTimeChange>;

  /**
   * Defaults to `Constants.DEFAULT_VARIATION`. Populated later.
   */
  @:jignored
  public var variation:String;

  public function new(songName:String, artist:String, ?charter:String, ?variation:String)
  {
    this.version = SongRegistry.SONG_METADATA_VERSION;
    this.songName = songName;
    this.artist = artist;
    this.charter = (charter == null) ? null : charter;
    this.timeFormat = 'ms';
    this.divisions = null;
    this.offsets = new SongOffsets();
    this.timeChanges = [new SongTimeChange(0, 100)];
    this.looped = false;
    this.playData = new SongPlayData();
    this.playData.songVariations = [];
    this.playData.difficulties = [];
    this.playData.characters = new SongCharacterData('bf', 'gf', 'dad');
    this.playData.stage = 'mainStage';
    this.playData.noteStyle = Constants.DEFAULT_NOTE_STYLE;
    this.generatedBy = SongRegistry.DEFAULT_GENERATEDBY;
    // Variation ID.
    this.variation = (variation == null) ? Constants.DEFAULT_VARIATION : variation;
  }

  /**
   * Create a copy of this SongMetadata with the same information.
   * @param newVariation Set to a new variation ID to change the new metadata.
   * @return The cloned SongMetadata
   */
  public function clone():SongMetadata
  {
    var result:SongMetadata = new SongMetadata(this.songName, this.artist, this.charter, this.variation);
    result.version = this.version;
    result.timeFormat = this.timeFormat;
    result.divisions = this.divisions;
    result.offsets = this.offsets != null ? this.offsets.clone() : new SongOffsets(); // if no song offsets found (aka null), so just create new ones
    result.timeChanges = this.timeChanges.deepClone();
    result.looped = this.looped;
    result.playData = this.playData.clone();
    result.generatedBy = this.generatedBy;

    return result;
  }

  /**
   * Serialize this SongMetadata into a JSON string.
   * @param pretty Whether the JSON should be big ol string (false),
   * or formatted with tabs (true)
   * @return The JSON string.
   */
  public function serialize(pretty:Bool = true,
    ?params:json2object.JsonWriterParams):String
  {
    // Update generatedBy and version before writing.
    updateVersionToLatest();

    final previewStartMs:Float = playData.previewStart;
    final previewEndMs:Float = playData.previewEnd;

    // This might not be a very wise hack, but it works.
    #if FEATURE_CHART_EDITOR
    if (Std.isOfType(FlxG.state, ChartEditorState))
    {
      var state:ChartEditorState = cast(FlxG.state, ChartEditorState);

      final songLength:Float = playData.previewSongLength ?? @:privateAccess state.songLengthInMs;
      if (playData.previewStart > 1) playData.previewStart /= songLength;
      if (playData.previewEnd > 1) playData.previewEnd /= songLength;
    }
    #end

    var skippedOffsets:Map<String, Float> = [];
    if (offsets != null && offsets.altInstrumentals != null)
    {
      var enabled:Array<String> = playData?.characters?.altInstrumentals ?? [];
      for (id in [for (key in offsets.altInstrumentals.keys()) key])
      {
        if (enabled.contains(id)) continue;
        skippedOffsets.set(id, offsets.altInstrumentals.get(id) ?? 0.0);
        offsets.altInstrumentals.remove(id);
      }
    }

    var writer = new json2object.JsonWriter<SongMetadata>(params ?? {
      ignoreNullOptionals: true,
      ignoreDefaults: true
    });
    // I believe @:jignored should be ignored by the writer?
    // var output = this.clone();
    // output.variation = null; // Not sure how to make a field optional on the reader and ignored on the writer.
    var result:String = writer.write(this, pretty ? ' ' : null);

    playData.previewStart = previewStartMs;
    playData.previewEnd = previewEndMs;

    var restoreOffsets:Null<SongOffsets> = offsets;
    if (restoreOffsets != null) for (id => value in skippedOffsets)
      restoreOffsets.altInstrumentals.set(id, value);

    return result;
  }

  public function updateVersionToLatest():Void
  {
    this.version = SongRegistry.SONG_METADATA_VERSION;
    this.generatedBy = SongRegistry.DEFAULT_GENERATEDBY;
  }

  /**
   * Produces a string representation suitable for debugging.
   */
  public function toString():String
  {
    return 'SongMetadata(${this.songName} by ${this.artist}, charted by ${this.charter}, variation ${this.variation})';
  }
}

enum abstract SongTimeFormat(String) from String to String
{
  var TICKS = 'ticks';
  var FLOAT = 'float';
  var MILLISECONDS = 'ms';
}

class SongTimeChange implements ICloneable<SongTimeChange>
{
  public static final DEFAULT_SONGTIMECHANGE:SongTimeChange = new SongTimeChange(0, 100);
  public static final DEFAULT_SONGTIMECHANGES:Array<SongTimeChange> = [DEFAULT_SONGTIMECHANGE];
  static final DEFAULT_BEAT_TUPLETS:Array<Int> = [4, 4, 4, 4];
  static final DEFAULT_BEAT_TIME:Null<Float> = null; // Later, null gets detected and recalculated.

  /**
   * Timestamp in specified `timeFormat`.
   */
  @:alias("t")
  public var timeStamp:Float;

  @:jignored
  public var stepTime:Float;

  /**
   * Time in beats (int). The game will calculate further beat values based on this one,
   * so it can do it in a simple linear fashion.
   */
  @:optional @:alias("b")
  public var beatTime:Float;

  @:jignored
  public var measureTime:Float;

  // These kinds of values are used a lot during Conductor calculation so we cache them.
  @:jignored
  var _stepLengthMs:Null<Float>;
  @:jignored
  var _beatLengthMs:Null<Float>;
  @:jignored
  var _measureLengthMs:Null<Float>;

  /**
   * Quarter notes per minute (float). Cannot be empty in the first element of the list,
   * but otherwise it's optional, and defaults to the value of the previous element.
   */
  @:alias("bpm")
  public var bpm(default, set):Float;

  function set_bpm(value:Float):Float
  {
    this.bpm = value;
    reset();

    return value;
  }

  /**
   * Time signature numerator (int). Optional, defaults to 4.
   */
  @:default(4) @:optional @:alias("n")
  public var timeSignatureNum(default, set):Int;

  function set_timeSignatureNum(value:Int):Int
  {
    this.timeSignatureNum = value;
    reset();

    return value;
  }

  /**
   * Time signature denominator (int). Optional, defaults to 4. Should only ever be a power of two.
   */
  @:default(4) @:optional @:alias("d")
  public var timeSignatureDen(default, set):Int;

  function set_timeSignatureDen(value:Int):Int
  {
    this.timeSignatureDen = value;
    reset();

    return value;
  }

  /**
   * Beat tuplets (Array<int> or int). This defines how many steps each beat is divided into.
   * It can either be an array of length `n` (see above) or a single integer number.
   * Optional, defaults to `[4]`.
   */
  @:optional @:alias("bt")
  public var beatTuplets:Array<Int>;

  public function new(timeStamp:Float, bpm:Float, timeSignatureNum:Int = 4, timeSignatureDen:Int = 4, ?beatTime:Float, ?beatTuplets:Array<Int>)
  {
    this.timeStamp = timeStamp;

    // We don't want any of the accessor functions called while intiailizing.
    @:bypassAccessor
    {
      this.bpm = bpm;

      this.timeSignatureNum = timeSignatureNum;
      this.timeSignatureDen = timeSignatureDen;
    }
    reset();

    this.beatTime = beatTime == null ? DEFAULT_BEAT_TIME : beatTime;
    this.beatTuplets = beatTuplets == null ? DEFAULT_BEAT_TUPLETS : beatTuplets;
  }

  public function clone():SongTimeChange
  {
    return new SongTimeChange(this.timeStamp, this.bpm, this.timeSignatureNum, this.timeSignatureDen, this.beatTime, this.beatTuplets);
  }

  /**
   * Produces a string representation suitable for debugging.
   */
  public function toString():String
  {
    return 'SongTimeChange(${this.timeStamp}ms,${this.bpm}bpm)';
  }

  public function getStepLengthMs(?force:Bool = false):Float
  {
    if (_stepLengthMs != null && !force) return _stepLengthMs;

    return _stepLengthMs = getBeatLengthMs() / Constants.STEPS_PER_BEAT;
  }

  public function getBeatLengthMs(?force:Bool = false):Float
  {
    if (_beatLengthMs != null && !force) return _beatLengthMs;

    // Tied directly to BPM.
    return _beatLengthMs = ((Constants.SECS_PER_MIN / bpm) * Constants.MS_PER_SEC) * (4 / timeSignatureDen);
  }

  public function getMeasureLengthMs(?force:Bool = false):Float
  {
    if (_measureLengthMs != null && !force) return _measureLengthMs;

    return _measureLengthMs = getBeatLengthMs() * timeSignatureNum;
  }

  public function reset():Void
  {
    // Initalize first since all others dependent on this value.
    getBeatLengthMs(true);

    getStepLengthMs(true);
    getMeasureLengthMs(true);
  }
}

/**
 * Offsets to apply to the song's instrumental and vocals, relative to the chart.
 * These are intended to correct for issues with the chart, or with the song's audio (for example a 10ms delay before the song starts).
 * This is independent of the offsets applied in the user's settings, which are applied after these offsets and intended to correct for the user's hardware.
 */
class SongOffsets implements ICloneable<SongOffsets>
{
  /**
   * The offset, in milliseconds, to apply to the song's instrumental relative to the chart.
   * For example, setting this to `-10.0` will start the instrumental 10ms earlier than the chart.
   *
   * Setting this to `-5000.0` means the chart start 5 seconds into the song.
   * Setting this to `5000.0` means there will be 5 seconds of silence before the song starts.
   */
  @:optional @:default(0)
  public var instrumental:Float;

  /**
   * The offset, in milliseconds, to apply to the song's alternate instrumentals relative to the chart.
   */
  @:optional @:default([])
  public var altInstrumentals:Map<String, Float>;

  /**
   * The offset, in milliseconds, to apply to the song's vocals, relative to the song's base instrumental.
   * These are applied ON TOP OF the instrumental offset.
   */
  @:optional @:default([])
  public var vocals:Map<String, Float>;

  /**
   * The offset, in milliseconds, to apply to the songs vocals, relative to each alternate instrumental.
   * This is useful for the circumstance where, for example, an alt instrumental has a few seconds of lead in before the song starts.
   */
  @:optional @:default([])
  public var altVocals:Map<String, Map<String, Float>>;

  public function new(instrumental:Float = 0.0,
    ?altInstrumentals:Map<String, Float>,
    ?vocals:Map<String, Float>,
    ?altVocals:Map<String, Map<String, Float>>)
  {
    this.instrumental = instrumental;
    this.altInstrumentals = altInstrumentals == null ? new Map<String, Float>() : altInstrumentals;
    this.vocals = vocals == null ? new Map<String, Float>() : vocals;
    this.altVocals = altVocals == null ? new Map<String, Map<String, Float>>() : altVocals;
  }

  public function getNoteOffsetBeats(?instrumental:String):Float
  {
    if (instrumental == null || instrumental == '' || this.altInstrumentals == null) return 0.0;
    return this.altInstrumentals.get(instrumental) ?? 0.0;
  }

  public function getInstrumentalOffset(?instrumental:String):Float
  {
    return this.instrumental;
  }

  public function setInstrumentalOffset(value:Float):Float
  {
    this.instrumental = value;
    return value;
  }

  public function getVocalOffset(charId:String, ?instrumental:String):Float
  {
    if (instrumental == null)
    {
      if (!this.vocals.exists(charId)) return 0.0;
      return this.vocals.get(charId);
    }
    else
    {
      if (!this.altVocals.exists(instrumental)) return 0.0;
      if (!this.altVocals.get(instrumental).exists(charId)) return 0.0;
      return this.altVocals.get(instrumental).get(charId);
    }
  }

  public function setVocalOffset(charId:String, value:Float):Float
  {
    this.vocals.set(charId, value);
    return value;
  }

  public function clone():SongOffsets
  {
    var result:SongOffsets = new SongOffsets(this.instrumental);
    result.altInstrumentals = this.altInstrumentals.clone();
    result.vocals = this.vocals.clone();
    result.altVocals = this.altVocals.clone();

    return result;
  }

  /**
   * Produces a string representation suitable for debugging.
   */
  public function toString():String
  {
    return 'SongOffsets(${this.instrumental}ms, ${this.altInstrumentals}, ${this.vocals}, ${this.altVocals})';
  }
}

/**
 * Metadata for a song only used for the music.
 * For example, the menu music.
 */
class SongMusicData implements ICloneable<SongMusicData>
{
  /**
   * A semantic versioning string for the song data format.
   *
   */
  @:jcustomparse(funkin.data.DataParse.semverVersion) @:jcustomwrite(funkin.data.DataWrite.semverVersion)
  public var version:Version;

  @:default("Unknown")
  public var songName:String;
  @:default("Unknown")
  public var artist:String;
  @:optional @:default(96)
  public var divisions:Null<Int>; // Optional field
  @:optional @:default(false)
  public var looped:Null<Bool>;
  // @:default(funkin.data.song.SongRegistry.DEFAULT_GENERATEDBY)
  public var generatedBy:String;
  // @:default(funkin.data.song.SongData.SongTimeFormat.MILLISECONDS)
  public var timeFormat:SongTimeFormat;
  // @:default(funkin.data.song.SongData.SongTimeChange.DEFAULT_SONGTIMECHANGES)
  public var timeChanges:Array<SongTimeChange>;

  /**
   * Defaults to `Constants.DEFAULT_VARIATION`. Populated later.
   */
  @:jignored
  public var variation:String;

  public function new(songName:String, artist:String, variation:String = 'default')
  {
    this.version = SongRegistry.SONG_CHART_DATA_VERSION;
    this.songName = songName;
    this.artist = artist;
    this.timeFormat = 'ms';
    this.divisions = null;
    this.timeChanges = [new SongTimeChange(0, 100)];
    this.looped = false;
    this.generatedBy = SongRegistry.DEFAULT_GENERATEDBY;
    // Variation ID.
    this.variation = variation == null ? Constants.DEFAULT_VARIATION : variation;
  }

  public function updateVersionToLatest():Void
  {
    this.version = SongRegistry.SONG_MUSIC_DATA_VERSION;
    this.generatedBy = SongRegistry.DEFAULT_GENERATEDBY;
  }

  public function clone():SongMusicData
  {
    var result:SongMusicData = new SongMusicData(this.songName, this.artist, this.variation);
    result.version = this.version;
    result.timeFormat = this.timeFormat;
    result.divisions = this.divisions;
    result.timeChanges = this.timeChanges.clone();
    result.looped = this.looped;
    result.generatedBy = this.generatedBy;

    return result;
  }

  /**
   * Produces a string representation suitable for debugging.
   */
  public function toString():String
  {
    return 'SongMusicData(${this.songName} by ${this.artist}, variation ${this.variation})';
  }
}

class SongPlayData implements ICloneable<SongPlayData>
{
  /**
   * The variations this song has. The associated metadata files should exist.
   */
  @:default([]) @:optional
  public var songVariations:Array<String>;

  /**
   * The difficulties contained in this song's chart file.
   */
  public var difficulties:Array<String>;

  /**
   * The characters used by this song.
   */
  public var characters:SongCharacterData;

  /**
   * The stage used by this song.
   */
  public var stage:String;

  /**
   * The note style used by this song.
   */
  public var noteStyle:String;

  /**
   * The difficulty ratings for this song as displayed in Freeplay.
   * Key is a difficulty ID.
   */
  @:optional @:default(['normal' => 0]) @:order(funkin.util.Constants.DEFAULT_DIFFICULTY_LIST_FULL)
  public var ratings:Map<String, Int>;

  /**
   * The album ID for the album to display in Freeplay.
   * If `null`, display no album.
   */
  @:optional
  public var album:Null<String>;

  /**
   * An external image link for the opponent's health icon.
   * This is used for Discord Rich Presence.
   */
  @:optional
  public var discordRPCImage:String;

  /**
   * The loading screen to use when this song is launched.
   * If `null` or `default`, the transition chosen by the caller is preserved.
   * Scripted Song classes can override Song.getLoadingScreenType() to return a full TransitionType, instead of this field .
   */
  @:optional
  public var loadingScreen:Null<String>;

  /**
   * The sticker pack for the song to use during transitions.
   * If `null`, display the character's sticker pack.
   */
  @:optional
  public var stickerPack:Null<String>;

  /**
   * The start time for the audio preview in Freeplay.
   * Defaults to 0 seconds in.
   * @since `2.2.2`
   */
  @:optional @:default(funkin.util.Constants.DEFAULT_PREVIEW_START_TIME)
  public var previewStart:Float;

  /**
   * The end time for the audio preview in Freeplay.
   * Defaults to 20% seconds in.
   * @since `2.2.2`
   */
  @:optional @:default(funkin.util.Constants.DEFAULT_PREVIEW_END_TIME)
  public var previewEnd:Float;

  /**
   * The length of the song in seconds, used for Freeplay previews.
   */
  @:jignored
  public var previewSongLength:Null<Float> = null;

  public function new()
  {
    ratings = new Map<String, Int>();
  }

  public function clone():SongPlayData
  {
    // TODO: This sucks! If you forget to update this you get weird behavior.
    var result:SongPlayData = new SongPlayData();
    result.songVariations = this.songVariations.clone();
    result.difficulties = this.difficulties.clone();
    result.characters = this.characters.clone();
    result.stage = this.stage;
    result.noteStyle = this.noteStyle;
    result.ratings = this.ratings.clone();
    result.album = this.album;
    result.stickerPack = this.stickerPack;
    result.loadingScreen = this.loadingScreen;
    result.previewStart = this.previewStart;
    result.previewEnd = this.previewEnd;
    result.previewSongLength = this.previewSongLength;

    return result;
  }

  /**
   * Produces a string representation suitable for debugging.
   */
  public function toString():String
  {
    return 'SongPlayData(${this.songVariations}, ${this.difficulties})';
  }
}

/**
 * Information about the characters used in this variation of the song.
 * Create a new variation if you want to change the characters.
 */
class SongCharacterData implements ICloneable<SongCharacterData>
{
  @:optional @:default('')
  public var player:String = '';
  @:optional @:default('')
  public var girlfriend:String = '';
  @:optional @:default('')
  public var opponent:String = '';
  @:optional @:default('')
  public var instrumental:String = '';
  @:optional @:default([])
  public var altInstrumentals:Array<String> = [];
  @:optional
  public var opponentVocals:Null<Array<String>> = null;
  @:optional
  public var playerVocals:Null<Array<String>> = null;

  public function new(player:String = '',
    girlfriend:String = '',
    opponent:String = '',
    instrumental:String = '',
    ?altInstrumentals:Array<String>,
    ?opponentVocals:Array<String>,
    ?playerVocals:Array<String>)
  {
    this.player = player;
    this.girlfriend = girlfriend;
    this.opponent = opponent;
    this.instrumental = instrumental;

    this.altInstrumentals = altInstrumentals ?? [];
    this.opponentVocals = opponentVocals ?? [opponent];
    this.playerVocals = playerVocals ?? [player];
  }

  public function clone():SongCharacterData
  {
    var result:SongCharacterData = new SongCharacterData(this.player, this.girlfriend, this.opponent, this.instrumental);

    if (this.altInstrumentals != null) result.altInstrumentals = this.altInstrumentals.clone();
    if (this.opponentVocals != null) result.opponentVocals = this.opponentVocals.clone();
    if (this.playerVocals != null) result.playerVocals = this.playerVocals.clone();

    return result;
  }

  /**
   * Produces a string representation suitable for debugging.
   */
  public function toString():String
  {
    return 'SongCharacterData(${this.player}, ${this.girlfriend}, ${this.opponent}, ${this.instrumental}, [${this.altInstrumentals.join(', ')}])';
  }
}

class SongChartData implements ICloneable<SongChartData> implements ISerializable
{
  @:jcustomparse(funkin.data.DataParse.semverVersion) @:jcustomwrite(funkin.data.DataWrite.semverVersion)
  public var version:Version;
  @:order(funkin.util.Constants.DEFAULT_DIFFICULTY_LIST_FULL)
  public var scrollSpeed:Map<String, Float>;
  public var events:Array<SongEventData>;
  @:order(funkin.util.Constants.DEFAULT_DIFFICULTY_LIST_FULL) @:jcustomparse(funkin.data.DataParse.songNotesMap)
  public var notes:Map<String, Array<SongNoteData>>;

  /**
   * Data used by the ingame editors, not necessary for gameplay.
   * @default `null`, to be populated only when needed by the game.
   */
  @:alias("_editor") @:optional
  public var editorData:Null<SongChartEditorData>;

  /**
   * Provides info about the song that output this chart.
   * When exporting, this should always be re-updated to `SongRegistry.DEFAULT_GENERATEDBY`,
   * so we know the last version that modified it.
   */
  public var generatedBy:String;

  /**
   * Defaults to `Constants.DEFAULT_VARIATION`. Populated later.
   */
  @:jignored
  public var variation:String;

  public function new(scrollSpeed:Map<String, Float>,
    events:Array<SongEventData>,
    notes:Map<String, Array<SongNoteData>>)
  {
    this.version = SongRegistry.SONG_CHART_DATA_VERSION;

    this.events = events;
    this.notes = notes;
    this.scrollSpeed = scrollSpeed;

    this.generatedBy = SongRegistry.DEFAULT_GENERATEDBY;
  }

  public function getScrollSpeed(diff:String = 'default'):Float
  {
    var result:Float = this.scrollSpeed.get(diff);

    if (result == 0.0 && diff != 'default') return getScrollSpeed('default');

    return (result == 0.0) ? 1.0 : result;
  }

  public function setScrollSpeed(value:Float, diff:String = 'default'):Float
  {
    this.scrollSpeed.set(diff, value);
    return value;
  }

  public function getNotes(diff:String):Array<SongNoteData>
  {
    var result:Array<SongNoteData> = this.notes.get(diff);

    if (result == null && diff != 'normal') return getNotes('normal');

    return (result == null) ? [] : result;
  }

  public function setNotes(value:Array<SongNoteData>, diff:String):Array<SongNoteData>
  {
    this.notes.set(diff, value);
    return value;
  }

  /**
   * Remove any difficulties in this chart which contain no notes.
   * You can add a blank difficulty back later from the Chart Editor Difficulty Toolbox.
   */
  public function removeEmptyDifficulties():Void
  {
    var difficultiesToRemove:Array<String> = [];
    for (key in this.notes.keys())
    {
      if (this.notes.get(key).length == 0)
      {
        difficultiesToRemove.push(key);
      }
    }

    for (diff in difficultiesToRemove)
    {
      this.notes.remove(diff);
      this.scrollSpeed.remove(diff);
    }
  }

  /**
   * Convert this SongChartData into a JSON string.
   */
  public function serialize(pretty:Bool = true,
    ?params:json2object.JsonWriterParams):String
  {
    // Update generatedBy and version before writing.
    updateVersionToLatest();

    // Clone the object to make potentially breaking edits before serializing,
    // such as removing invalid data.
    var sanitizedOutput = this.clone();
    sanitizedOutput.removeEmptyDifficulties();

    var writer = new json2object.JsonWriter<SongChartData>(params ?? {
      ignoreNullOptionals: true,
      ignoreDefaults: true
    });
    return writer.write(sanitizedOutput, pretty ? ' ' : null);
  }

  public function updateVersionToLatest():Void
  {
    this.version = SongRegistry.SONG_CHART_DATA_VERSION;
    this.generatedBy = SongRegistry.DEFAULT_GENERATEDBY;
  }

  public function clone():SongChartData
  {
    // We have to manually perform the deep clone here because Map.deepClone() doesn't work.
    var noteDataClone:Map<String, Array<SongNoteData>> = new Map<String, Array<SongNoteData>>();
    for (key in this.notes.keys())
    {
      noteDataClone.set(key, this.notes.get(key).deepClone());
    }
    var eventDataClone:Array<SongEventData> = this.events.deepClone();

    var result:SongChartData = new SongChartData(this.scrollSpeed.clone(), eventDataClone, noteDataClone);
    result.version = this.version;
    result.generatedBy = this.generatedBy;
    result.variation = this.variation;
    result.editorData = this.editorData;

    return result;
  }

  /**
   * Scan the chart for invalid song events (based on their positioning, data, or other events near them).
   *
   * @param difficulty The difficulty to scan. `null` to scan all difficulties.
   * @return The list of errors for the first invalid event found.
   */
  public function validateChartEvents(?difficulty:String):Array<String>
  {
    for (event in this.events)
    {
      if (event == null) continue;

      var errors:Array<String> = validateChartEvent(event, difficulty);
      if (errors.length > 0) return errors;
    }

    return [];
  }

  /**
   * Validate one song events (based on its positioning, data, or other events near them).
   *
   * @param event The event to scan.
   * @param difficulty The difficulty to scan. `null` to scan all difficulties.
   * @return A list of errors with that event, or `[]` if no errors exist.
   */
  public function validateChartEvent(event:SongEventData, ?difficulty:String):Array<String>
  {
    var eventHandler:Null<SongEvent> = event.getHandler();
    if (eventHandler == null) return [];

    var errors:Array<String> = eventHandler.validate(event, this, difficulty);
    return errors;
  }

  /**
   * Produces a string representation suitable for debugging.
   */
  public function toString():String
  {
    return 'SongChartData(${this.events.length} events, ${this.notes.size()} difficulties, ${generatedBy})';
  }
}

/**
 * The chart data used by the Chart Editor and other debug editors.
 * Located in `_editor`; the `_` prefix indicates optional debug data that isn't needed
 */
class SongChartEditorData implements ICloneable<SongChartEditorData>
{
  /**
   * A list of data for each layer in the Camera Editor.
   */
  public var eventLayers:Array<EventLayerData>;

  /**
   * Global comments for the chart, not tied to any specific difficulty.
   */
  public var comments:Array<CommentData>;

  /**
   * The comments of each difficulty, by difficulty ID.
   */
  @:optional
  public var difficultyComments:Null<Map<String, Array<CommentData>>>;

  @:optional @:default([])
  public var subBeats:Array<Float>;
  @:optional
  public var subBeatSnaps:Null<Map<String, Int>>;

  public function new()
  {
    this.eventLayers = [];
    this.comments = [];
    this.difficultyComments = new Map<String, Array<CommentData>>();
    this.subBeats = [];
    this.subBeatSnaps = new Map<String, Int>();
  }

  /**
   * Creates an independent copy of the data, with the same underlying data.
   * @return The cloned data.
   */
  public function clone():SongChartEditorData
  {
    var result:SongChartEditorData = new SongChartEditorData();

    result.eventLayers = this.eventLayers.clone();
    result.comments = this.comments.clone();
    var byDifficulty:Null<Map<String, Array<CommentData>>> = this.difficultyComments;
    if (byDifficulty != null)
    {
      var copied:Map<String, Array<CommentData>> = new Map<String, Array<CommentData>>();
      for (difficulty => list in byDifficulty)
      {
        copied.set(difficulty, list.clone());
      }
      result.difficultyComments = copied;
    }
    result.subBeats = (this.subBeats ?? []).copy();
    var snaps:Null<Map<String, Int>> = this.subBeatSnaps;
    result.subBeatSnaps = (snaps != null) ? snaps.copy() : new Map<String, Int>();

    return result;
  }

  /**
   * Creates an instance with default data, for use when no data is available.
   * @return The default data.
   */
  public static function buildDefault():SongChartEditorData
  {
    var result = new SongChartEditorData();

    result.eventLayers.push({
      name: 'Layer 1',
      color: '#FF0000'
    });

    return result;
  }

  public function toString():String
  {
    return 'SongChartEditorData(${eventLayers.length} layers, ${comments.length} comments})';
  }
}

/**
 * Provides the data for a layer in the Camera Editor.
 */
typedef EventLayerData =
{
  /**
   * The name of the layer.
   */
  var name:String;

  /**
   * The color associated with the layer.
   */
  var color:String;
}

typedef CommentData =
{
  /**
   * The timestamp of the comment. The timestamp is in the format of the song's time format.
   */
  var time:Float;

  /**
   * The text of the comment.
   */
  var text:String;

  /**
   * The color associated with the comment.
   */
  var color:String;

  @:optional
  var snap:Null<Int>;
}

/**
 * The raw underlying data for a song event.
 * This value gets wrapped in an `abstract` to allow operators to be overloaded.
 */
class SongEventDataRaw implements ICloneable<SongEventDataRaw>
{
  /**
   * The timestamp of the event. The timestamp is in the format of the song's time format.
   */
  @:alias("t")
  public var time(default, set):Float;

  function set_time(value:Float):Float
  {
    _stepTime = null;
    return time = value;
  }

  /**
   * The kind of the event.
   * Examples include "FocusCamera" and "PlayAnimation"
   * Custom events can be added by scripts with the `ScriptedSongEvent` class.
   */
  @:alias("e")
  public var eventKind:String;

  /**
   * The data for the event.
   * This can allow the event to include information used for custom behavior.
   * This is usually a struct containing multiple fields as defined in the event schema.
   */
  @:alias("v") @:optional
  public var value:Dynamic;

  /**
   * The name of the layer this event appears on in the Camera Editor.
   * @default `null`, excluded from chart data unless explicitly set by the editor.
   */
  @:alias("_layer") @:optional
  public var editorLayer:Null<String>;

  /**
   * Whether this event has been activated.
   * This is only used internally by the game during gameplay. It should not be serialized.
   */
  @:jignored
  public var activated:Bool;

  public function new(time:Float, eventKind:String, ?value:Dynamic, ?editorLayer:Null<String>)
  {
    this.time = time;
    this.eventKind = eventKind;
    this.value = value;
    this.editorLayer = editorLayer;

    this.activated = false;
  }

  /**
   * The cached step time of the event. Should not be serialized in case the BPM of the song changes.
   */
  @:jignored
  var _stepTime:Null<Float> = null;

  /**
   * Get the position of the event in the song, in steps.
   * This value is cached for performance. Use `force` to require a recalculation.
   *
   * @param force Force the value to be recalculated.
   * @return The position of the event in the song, in steps.
   */
  public function getStepTime(?conductor:Conductor, force:Bool = false):Float
  {
    if (_stepTime != null && !force) return _stepTime;

    return _stepTime = (conductor ?? Conductor.instance).getTimeInSteps(this.time);
  }

  @:jignored
  var _activationTime:Null<Float> = null;
  @:jignored
  var _validationErrors:Null<Array<String>> = null;

  /**
   * Get the timestamp at which `handleEvent()` should be called for this event.
   * This may be offset relative to `time`, which indicates where the event is placed in the chart.
   *
   * @return The position of the event in the song, in milliseconds.
   */
  public function getActivationTime(?conductor:Conductor):Float
  {
    return _activationTime = this.getHandler()?.calculateActivationTime(this, conductor ?? Conductor.instance) ?? this.time;
  }

  /**
   * Clone this event data, creating an independent instance with identical data.
   * @return The newly created event data.
   */
  public function clone():SongEventDataRaw
  {
    return new SongEventDataRaw(this.time, this.eventKind, this.value, this.editorLayer);
  }

  /**
   * If the value is an anonymous structure, return it as a struct.
   * Otherwise, return the value as a struct with the current value as the value of
   *   the first key in the event schema.
   * Good for compatibility with older charts, where event values were a single number.
   *
   * @return The value as a struct.
   */
  public function valueAsStruct():Dynamic
  {
    if (this.value == null) return ({
    });

    if (!Std.isOfType(this.value, Array) && Reflect.isObject(this.value))
    {
      // We enter this case if the value is a struct.
      return cast this.value;
    }
    else
    {
      // Value is not a struct, it must be converted.
      var defaultKey:String = getSchema().getFirstField()?.name;

      var result:haxe.DynamicAccess<Dynamic> = {};
      result.set(defaultKey, this.value);

      return cast result;
    }
  }

  public function getHandler():Null<SongEvent>
  {
    return SongEventRegistry.getEvent(this.eventKind);
  }

  /**
   * Retrieve the SongEventSchema for this event.
   * @return The schema, or `null` if not found.
   */
  public function getSchema():Null<SongEventSchema>
  {
    return SongEventRegistry.getEventSchema(this.eventKind);
  }

  /**
   * Retrieve a field from this event's data, as a `Dynamic` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getDynamic(key:String):Null<Dynamic>
  {
    if (this.value == null) return null;

    var valueStruct:haxe.DynamicAccess<Dynamic> = valueAsStruct();

    return valueStruct.get(key);
  }

  /**
   * Retrieve a field from this event's data, as a `Bool` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getBool(key:String):Null<Bool>
  {
    var result:Dynamic = getDynamic(key);

    if (result == null) return null;
    if (Std.isOfType(result, Bool)) return result;
    if (result == 'true') return true;
    if (result == 'false') return false;

    return cast result;
  }

  /**
   * Retrieve a field from this event's data, as an `Int` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getInt(key:String):Null<Int>
  {
    var result:Dynamic = getDynamic(key);
    if (result == null) return null;
    if (Std.isOfType(result, Int)) return result;
    if (Std.isOfType(result, String)) return Std.parseInt(cast result);

    return cast result;
  }

  /**
   * Retrieve a field from this event's data, as a `Float` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getFloat(key:String):Null<Float>
  {
    var result:Dynamic = getDynamic(key);
    if (result == null) return null;
    if (Std.isOfType(result, Float)) return result;
    if (Std.isOfType(result, String)) return Std.parseFloat(cast result);

    return cast result;
  }

  /**
   * Retrieve a field from this event's data, as a `String` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getString(key:String):String
  {
    var result:Dynamic = getDynamic(key);
    if (result == null) return null;
    if (Std.isOfType(result, String)) return result;

    return '${result}';
  }

  /**
   * Retrieve a field from this event's data, as an `Array<Dynamic>` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getArray(key:String):Array<Dynamic>
  {
    var result:Dynamic = getDynamic(key);
    if (result == null) return null;
    return cast result;
  }

  /**
   * Retrieve a field from this event's data, as an `Array<Bool>` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getBoolArray(key:String):Array<Bool>
  {
    var result:Dynamic = getDynamic(key);
    if (result == null) return null;
    return cast result;
  }

  /**
   * Retrieve a field from this event's data, as an `Array<Float>` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getFloatArray(key:String):Array<Float>
  {
    var result:Dynamic = getDynamic(key);
    if (result == null) return null;
    return cast result;
  }

  /**
   * Retrieve a field from this event's data, as an `Array<String>` value.
   * @param key The name of the field to retrieve.
   * @return The field value, or `null` if not provided.
   */
  public function getStringArray(key:String):Array<String>
  {
    var result:Dynamic = getDynamic(key);
    if (result == null) return null;
    return cast result;
  }

  /**
   * Assign a field from this event's data.
   * @param key The name of the field to assign.
   * @param newValue The new value to assign.
   */
  public function set(key:String, newValue:Dynamic):Void
  {
    var valueStruct:haxe.DynamicAccess<Dynamic> = valueAsStruct();
    valueStruct.set(key, newValue);
    this.value = valueStruct;
  }

  /**
   * Round a number to 3 decimals for showing.
   */
  static function tidyTooltipNumber(value:Dynamic):Dynamic
  {
    if (!Std.isOfType(value, Float) || Std.isOfType(value, Int)) return value;
    return Math.round((value : Float) * 1000) / 1000;
  }

  /**
   * Build the tooltip string for this particular instance of the song event.
   * @return A tooltip string, containing readable values for the event's data.
   */
  public function buildTooltip():String
  {
    var eventHandler = getHandler();
    var eventSchema = getSchema();

    if (eventSchema == null) return 'Unknown Event: ${this.eventKind}';

    var result = '${eventHandler.getTitle()}';

    var valueStruct:haxe.DynamicAccess<Dynamic> = valueAsStruct();

    for (fieldName in eventSchema.listAllFieldNames())
    {
      var fieldValue:Dynamic = tidyTooltipNumber(valueStruct.exists(fieldName) ? valueStruct.get(fieldName) : eventSchema.getDefaultFieldValue(fieldName));

      var title:String = eventSchema.getByName(fieldName)?.title ?? 'UnknownField';
      var valueStr:String = eventSchema.stringifyFieldValue(fieldName, fieldValue) ?? 'UnknownValue';

      result += '\n- ${title}: ${valueStr}';
    }

    for (pair in valueStruct.keyValueIterator())
    {
      var fieldName:String = pair.key;
      var fieldValue:Dynamic = tidyTooltipNumber(pair.value);

      // Already populated above.
      if (eventSchema.hasField(fieldName)) continue;

      var title:String = eventSchema.getByName(fieldName)?.title ?? 'Unknown Field ($fieldName)';
      var valueStr:String = eventSchema.stringifyFieldValue(fieldName, fieldValue) ?? 'Unknown Value ($fieldValue)';

      result += '\n- ${title}: ${valueStr}';
    }

    // `_validationErrors` holds results of `validateChartEvent(event)` cached by the editor.
    if (_validationErrors != null && _validationErrors.length > 0)
    {
      result += '\n\nERRORS:';
      for (error in _validationErrors)
      {
        result += '\n- ${error}';
      }
    }

    return result;
  }

  public function toString():String
  {
    return 'SongEventData(${this.time}ms, ${this.eventKind} [${this.value}])';
  }
}

/**
 * Wrap SongEventData in an abstract so we can overload operators.
 */
@:forward(time, eventKind, value, activated, editorLayer, getStepTime, editorLayer, getActivationTime, clone, getHandler, getSchema, getDynamic, getBool, getInt, getFloat, getString, getArray, getBoolArray, set, buildTooltip, valueAsStruct)
abstract SongEventData(SongEventDataRaw) from SongEventDataRaw to SongEventDataRaw
{
  public function new(time:Float, eventKind:String, ?value:Dynamic, ?editorLayer:String)
  {
    this = new SongEventDataRaw(time, eventKind, value, editorLayer);
  }

  /**
   * Create an independent copy of this event with the same underlying data.
   * @return The newly created event.
   */
  public function clone():SongEventData
  {
    var result:SongEventData = new SongEventData(this.time, this.eventKind, this.value, this.editorLayer);
    result.editorLayer = this.editorLayer;
    return result;
  }

  /**
   * @return A list of cached validation errors for this event.
   */
  public function getValidationErrors():Array<String>
  {
    @:privateAccess
    return this._validationErrors ?? [];
  }

  /**
   * @param errors A list of validation errors to cache in this event.
   */
  function cacheValidationErrors(errors:Array<String>):Void
  {
    @:privateAccess // @:allow doesn't work on abstracts I guess.
    this._validationErrors = errors;
  }

  /**
   * Check whether this event is equal to another event.
   * Ex. `event1 == event2`
   *
   * @param other The other event to compare.
   * @return Whether the events have the same time, kind, and data.
   */
  @:op(A == B)
  public function op_equals(other:SongEventData):Bool
  {
    if (this == null) return other == null;
    if (other == null) return false;
    return this.time == other.time && this.eventKind == other.eventKind && this.value == other.value;
  }

  /**
   * Check whether this event is not equal to another event.
   * Ex. `event1 != event2`
   *
   * @param other The other event to compare.
   * @return Whether the events have a different same time, kind, or data.
   */
  @:op(A != B)
  public function op_notEquals(other:SongEventData):Bool
  {
    if (this == null) return other != null;
    if (other == null) return true;
    return this.time != other.time || this.eventKind != other.eventKind || this.value != other.value;
  }

  /**
   * Check whether this event is later than another event.
   * Ex. `event1 > event2`
   *
   * @param other The other event to compare.
   * @return Bool
   */
  @:op(A > B)
  public function op_greaterThan(other:SongEventData):Bool
  {
    return this.time > other.time;
  }

  /**
   * Check whether this event is earlier than another event.
   * Ex. `event1 < event2`
   *
   * @param other The other event to compare.
   * @return Whether this event is earlier than the other event.
   */
  @:op(A < B)
  public function op_lessThan(other:SongEventData):Bool
  {
    return this.time < other.time;
  }

  /**
   * Check whether this event is later than or at the same time as another event.
   * Ex. `event1 >= event2`
   *
   * @param other The other event to compare.
   * @return Whether this event is later than or at the same time as the other event.
   */
  @:op(A >= B)
  public function op_greaterThanOrEquals(other:SongEventData):Bool
  {
    return this.time >= other.time;
  }

  /**
   * Check whether this event is earlier than or at the same time as another event.
   * Ex. `event1 <= event2`
   *
   * @param other The other event to compare.
   * @return Whether this event is earlier than or at the same time as the other event.
   */
  @:op(A <= B)
  public function op_lessThanOrEquals(other:SongEventData):Bool
  {
    return this.time <= other.time;
  }

  /**
   * Produces a string representation of this event, suitable for debugging.
   */
  public function toString():String
  {
    return 'SongEventData(${this.editorLayer ?? 'Default'}: ${this.time}ms, ${this.eventKind}: ${this.value})';
  }
}

/**
 * The underlying data for a single note.
 */
class SongNoteDataRaw implements ICloneable<SongNoteDataRaw>
{
  /**
   * The timestamp of the note. The timestamp is in the format of the song's time format.
   */
  @:alias("t")
  public var time(default, set):Float;

  function set_time(value:Float):Float
  {
    _stepTime = null;
    return time = value;
  }

  /**
   * Data for the note. Represents the index on the strumline.
   * 0 = left, 1 = down, 2 = up, 3 = right
   * `floor(direction / strumlineSize)` specifies which strumline the note is on.
   * 0 = player, 1 = opponent, etc.
   */
  @:alias("d")
  public var data:Int;

  /**
   * Length of the note, if applicable.
   * Defaults to 0 for single notes.
   */
  @:alias("l") @:default(0) @:optional
  public var length(default, set):Float;

  function set_length(value:Float):Float
  {
    _stepLength = null;
    return length = value;
  }

  /**
   * The kind of the note.
   * This can allow the note to include information used for custom behavior.
   * Defaults to `null` for no kind.
   */
  @:alias("k") @:optional @:isVar
  public var kind(get, set):Null<String> = null;

  function get_kind():Null<String>
  {
    if (this.kind == null || this.kind == '') return null;

    return this.kind;
  }

  function set_kind(value:Null<String>):Null<String>
  {
    if (value == '') value = null;
    return this.kind = value;
  }

  /**
   * The parameters for the note.
   * Used for custom behavior on custom note kinds. Defaults to an empty array.
   */
  @:alias("p") @:default([]) @:optional
  public var params:Array<NoteParamData>;

  public function new(time:Float, data:Int, length:Float = 0, kind:String = '', ?params:Array<NoteParamData>)
  {
    this.time = time;
    this.data = data;
    this.length = length;
    this.kind = kind;
    this.params = params ?? [];
  }

  /**
   * The direction of the note, if applicable.
   * Strips the strumline index from the data.
   *
   * 0 = left, 1 = down, 2 = up, 3 = right
   *
   * @param strumlineSize The size of the strumline for the current song. Defaults to 4.
   * @return The direction of the note as an index.
   */
  public inline function getDirection(strumlineSize:Int = 4):Int
  {
    return this.data % strumlineSize;
  }

  /**
   * The name of the direction of the note, if applicable.
   * Strips the strumline index from the data.
   *
   * @param strumlineSize The size of the strumline for the current song. Defaults to 4.
   * @return The direction of the note as a name.
   */
  public function getDirectionName(strumlineSize:Int = 4):String
  {
    return SongNoteData.buildDirectionName(this.data, strumlineSize);
  }

  /**
   * The strumline index of the note, if applicable.
   * Strips the direction from the data.
   *
   * 0 = player, 1 = opponent, etc.
   *
   * @param strumlineSize The size of the strumline for the current song. Defaults to 4.
   * @return The strumline index of the note.
   */
  public function getStrumlineIndex(strumlineSize:Int = 4):Int
  {
    return Math.floor(this.data / strumlineSize);
  }

  /**
   * Returns true if the note is one that Boyfriend should try to hit (i.e. it's on his side).
   * TODO: The name of this function is a little misleading; what about mines?
   * @param strumlineSize Defaults to 4.
   * @return True if it's Boyfriend's note.
   */
  public function getMustHitNote(strumlineSize:Int = 4):Bool
  {
    return getStrumlineIndex(strumlineSize) == 0;
  }

  /**
   * The position of the note in the song, in steps.
   * Calculated from the time and the BPM.
   * Cached for performance. Set to `null` to recalculate.
   */
  @:jignored
  var _stepTime:Null<Float> = null;

  /**
   * @param force Set to `true` to force recalculation (good after BPM changes)
   * @return The position of the note in the song, in steps.
   */
  public function getStepTime(force:Bool = false):Float
  {
    if (_stepTime != null && !force) return _stepTime;

    return _stepTime = Conductor.instance.getTimeInSteps(this.time);
  }

  /**
   * The length of the note, if applicable, in steps.
   * Calculated from the length and the BPM.
   * Cached for performance. Set to `null` to recalculate.
   */
  @:jignored
  var _stepLength:Null<Float> = null;

  /**
   * @param force Set to `true` to force recalculation (good after BPM changes)
   * @return The length of the hold note in steps, or `0` if this is not a hold note.
   */
  public function getStepLength(force = false):Float
  {
    if (this.length <= 0) return 0.0;

    if (_stepLength != null && !force) return _stepLength;

    return _stepLength = Conductor.instance.getTimeInSteps(this.time + this.length) - getStepTime();
  }

  /**
   * Set the length of the hold note, in steps.
   * @param value The desired length of the hold note, in steps. Use `0` to make this a tap note.
   */
  public function setStepLength(value:Float):Void
  {
    if (value <= 0)
    {
      this.length = 0.0;
    }
    else
    {
      var endStep:Float = getStepTime() + value;
      var endMs:Float = Conductor.instance.getStepTimeInMs(endStep);
      var lengthMs:Float = endMs - this.time;

      this.length = lengthMs;
    }

    // Recalculate the step length next time it's requested.
    _stepLength = null;
  }

  /**
   * Clone the `params` data for this node, creating a new independent instance.
   * @return A new array of cloned `NoteParamData` instances.
   */
  public function cloneParams():Array<NoteParamData>
  {
    var newParams:Array<NoteParamData> = [];
    for (param in this.params)
    {
      newParams.push(param.clone());
    }
    return newParams;
  }

  /**
   * Clone this song note data, creating a new independent instance with identical data.
   * @return The newly created song note data.
   */
  public function clone():SongNoteDataRaw
  {
    return new SongNoteDataRaw(this.time, this.data, this.length, this.kind, cloneParams());
  }

  public function toString():String
  {
    return
      'SongNoteData(${this.time}ms, '
      + (this.length > 0 ? '[${this.length}ms hold]' : '')
      + ' ${this.data}'
      + (this.kind != '' ? ' [kind: ${this.kind}])' : ')');
  }

  /**
   * Build a tooltip string for this note, as seen when hovering in the Chart Editor.
   * @return The tooltip string to display.
   */
  public function buildTooltip():String
  {
    if ((this.kind?.length ?? 0) == 0) return '';

    var noteKind:Null<NoteKind> = NoteKindManager.getNoteKind(this.kind);
    var noteKindDesc:String = noteKind?.description ?? this.kind;

    var result:String = 'Kind: $noteKindDesc';
    if (this.params.length == 0) return result;

    result += '\nParams:';

    for (param in params)
    {
      result += '\n- ${param.name}: ${param.value}';
    }

    return result;
  }
}

/**
 * Wrap SongNoteData in an abstract so we can overload operators.
 */
@:forward
abstract SongNoteData(SongNoteDataRaw) from SongNoteDataRaw to SongNoteDataRaw
{
  public function new(time:Float, data:Int, length:Float = 0, kind:String = '', ?params:Array<NoteParamData>)
  {
    this = new SongNoteDataRaw(time, data, length, kind, params);
  }

  public static function buildDirectionName(data:Int, strumlineSize:Int = 4):String
  {
    switch (data % strumlineSize)
    {
      case 0:
        return 'Left';
      case 1:
        return 'Down';
      case 2:
        return 'Up';
      case 3:
        return 'Right';
      default:
        return 'Unknown';
    }
  }

  /**
   * Whether this note is a hold note.
   */
  @:jignored
  public var isHoldNote(get, never):Bool;

  function get_isHoldNote():Bool
  {
    return this.length > 0;
  }

  /**
   * Determine if two notes are equal.
   * Ex. `note1 == note2`
   *
   * @param other The other note to compare.
   * @return Whether the two notes have equal data.
   */
  @:op(A == B)
  public function op_equals(other:SongNoteData):Bool
  {
    // Handle the case where one value is null.
    if (this == null) return other == null;
    if (other == null) return false;

    if ((this.kind ?? '') != (other.kind ?? '')) return false;

    return this.time == other.time && this.data == other.data && this.length == other.length && paramsEqual(other);
  }

  @:op(A != B)
  public function op_notEquals(other:SongNoteData):Bool
  {
    return !op_equals(other);
  }

  /**
   * Compare the `params` of two notes by value, since clones get new param arrays.
   */
  function paramsEqual(other:SongNoteData):Bool
  {
    var a:Array<NoteParamData> = this.params ?? [];
    var b:Array<NoteParamData> = other.params ?? [];
    if (a.length != b.length) return false;
    for (i in 0...a.length)
    {
      if (a[i].name != b[i].name || a[i].value != b[i].value) return false;
    }
    return true;
  }

  @:op(A > B)
  public function op_greaterThan(other:SongNoteData):Bool
  {
    if (other == null) return false;

    return this.time > other.time;
  }

  @:op(A < B)
  public function op_lessThan(other:SongNoteData):Bool
  {
    if (other == null) return false;

    return this.time < other.time;
  }

  @:op(A >= B)
  public function op_greaterThanOrEquals(other:SongNoteData):Bool
  {
    if (other == null) return false;

    return this.time >= other.time;
  }

  @:op(A <= B)
  public function op_lessThanOrEquals(other:SongNoteData):Bool
  {
    if (other == null) return false;

    return this.time <= other.time;
  }

  public function clone():SongNoteData
  {
    return new SongNoteData(this.time, this.data, this.length, this.kind, this.params);
  }

  /**
   * Produces a string representation suitable for debugging.
   */
  public function toString():String
  {
    return
      'SongNoteData(${this.time}ms, '
      + (this.length > 0 ? '[${this.length}ms hold]' : '')
      + ' ${this.data}'
      + (this.kind != '' ? ' [kind: ${this.kind}])' : ')');
  }
}

class NoteParamData implements ICloneable<NoteParamData>
{
  @:alias("n")
  public var name:String;
  @:alias("v")
  public var value:Dynamic;

  public function new(name:String, value:Dynamic)
  {
    this.name = name;
    this.value = value;
  }

  public function clone():NoteParamData
  {
    return new NoteParamData(this.name, this.value);
  }

  public function toString():String
  {
    return 'NoteParamData(${this.name}, ${this.value})';
  }
}
