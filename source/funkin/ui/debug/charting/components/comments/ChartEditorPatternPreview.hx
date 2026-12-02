package funkin.ui.debug.charting.components.comments;

#if FEATURE_CHART_EDITOR
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.song.SongData.CommentData;
import funkin.data.song.SongData.SongNoteData;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.ui.debug.charting.components.grid.ChartEditorWaveformSprite;
import funkin.ui.debug.charting.components.notes.ChartEditorHoldNoteSprite;
import funkin.ui.debug.charting.components.notes.ChartEditorNoteSprite;
import funkin.ui.debug.charting.handlers.chart.ChartEditorCommentHandler;
import funkin.ui.debug.charting.handlers.editor.ChartEditorThemeHandler;
import haxe.ds.ObjectMap;

/**
 * A pattern written in a comment.
 */
typedef ChartEditorPattern =
{
  var notes:Array<ChartEditorPatternNote>;

  /**
   * How many snaps the pattern covers, hold tails included.
   */
  var length:Int;

  var hasPlayer:Bool;
  var hasOpponent:Bool;
}

/**
 * One note of a pattern. `step` and `hold` are counted in snaps.
 */
typedef ChartEditorPatternNote =
{
  var step:Int;
  var data:Int;
  var hold:Int;
}

/**
 * A pattern placed on the song, ready to preview or apply.
 */
typedef ChartEditorPlacedPattern =
{
  var comment:CommentData;
  var pattern:ChartEditorPattern;
  var notes:Array<SongNoteData>;
  var startMs:Float;
  var lastMs:Float;
  var endMs:Float;

  /**
   * The song time of every snap in the pattern, plus the one right after it.
   */
  var stepMs:Array<Float>;

  /**
   * The color of the comment the pattern is written in.
   */
  var color:FlxColor;
}

/**
 * The stretch of one side's vocal waveform that runs under a pattern.
 */
typedef ChartEditorPatternWave =
{
  var sprite:ChartEditorWaveformSprite;
  var opponent:Bool;
  var top:Float;
  var bottom:Float;
}

/**
 * The lane right of the grid that previews the patterns written in comments, next to the real chart.
 */
@:access(funkin.ui.debug.charting.ChartEditorState)
@:access(funkin.ui.debug.charting.components.grid.ChartEditorWaveformSprite)
@:access(funkin.play.notes.SustainTrail)
class ChartEditorPatternPreview extends FlxGroup
{
  /**
   * Space between the lane and the comment panels.
   */
  static final LANE_GAP:Float = 10;

  static final LABEL_HEIGHT:Float = 18;

  /**
   * How thick the frame around a pattern is. It takes the color of the comment.
   */
  static final FRAME_SIZE:Float = 2;

  static final LINE_SIZE:Float = 2;

  static final PATTERN_LINE:EReg = ~/^M?[0-8=~\[\]]+$/;
  static final PATTERN_NOTE:EReg = ~/[1-8]/;

  /**
   * How much room the lane takes right now. Zero while no pattern is on screen.
   */
  public var laneWidth(default, null):Float = 0;

  var state:ChartEditorState;
  var backs:FlxTypedGroup<FlxSprite> = new FlxTypedGroup<FlxSprite>();
  var fills:FlxTypedGroup<FlxSprite> = new FlxTypedGroup<FlxSprite>();
  var lines:FlxTypedGroup<FlxSprite> = new FlxTypedGroup<FlxSprite>();
  var labels:FlxTypedGroup<FlxText> = new FlxTypedGroup<FlxText>();
  var waves:FlxTypedGroup<ChartEditorWaveformSprite> = new FlxTypedGroup<ChartEditorWaveformSprite>();
  var holdSprites:FlxTypedGroup<ChartEditorHoldNoteSprite> = new FlxTypedGroup<ChartEditorHoldNoteSprite>();
  var noteSprites:FlxTypedGroup<ChartEditorNoteSprite> = new FlxTypedGroup<ChartEditorNoteSprite>();

  var placed:Array<ChartEditorPlacedPattern> = [];
  var placedBacks:Array<FlxSprite> = [];
  var placedFills:Array<FlxSprite> = [];
  var placedLines:Array<Array<FlxSprite>> = [];
  var placedLabels:Array<Null<FlxText>> = [];
  var placedNotes:Array<Array<ChartEditorNoteSprite>> = [];
  var placedHolds:Array<Array<Null<ChartEditorHoldNoteSprite>>> = [];
  var placedWaves:Array<Array<ChartEditorPatternWave>> = [];

  /**
   * The waveforms that run under each comment's pattern, kept until the pattern or the audio changes.
   */
  var waveCache:ObjectMap<CommentData, Array<ChartEditorPatternWave>> = new ObjectMap();

  /**
   * The parsed pattern of each comment, kept until its text changes.
   */
  var parsed:ObjectMap<CommentData, {text:String, pattern:Null<ChartEditorPattern>}> = new ObjectMap();

  public function new(state:ChartEditorState)
  {
    super();
    this.state = state;
    add(backs);
    add(fills);
    add(lines);
    add(waves);
    add(holdSprites);
    add(noteSprites);
    add(labels);
  }

  /**
   * Parse a pattern from the text of a comment. Returns `null` if the text has no pattern.
   *
   * @param text The text of the comment.
   * @return The pattern, or `null` if the text has none.
   */
  public static function parsePattern(text:String):Null<ChartEditorPattern>
  {
    var notes:Array<ChartEditorPatternNote> = [];
    var cursor:Int = 0;
    var hasPlayer:Bool = false;
    var hasOpponent:Bool = false;
    for (line in ~/\s+/g.split(text))
    {
      if (!PATTERN_LINE.match(line) || !PATTERN_NOTE.match(line)) continue;

      var mirrored:Bool = line.charAt(0) == 'M';
      var inChord:Bool = false;
      var last:Null<ChartEditorPatternNote> = null;
      for (i in 0...line.length)
      {
        var char:String = line.charAt(i);
        if (char == '[')
        {
          inChord = true;
          last = null;
          continue;
        }
        if (char == ']')
        {
          if (inChord) cursor++;
          inChord = false;
          last = null;
          continue;
        }
        if (char == '=')
        {
          if (last == null) continue;
          last.hold++;
          if (!inChord) cursor++;
          continue;
        }
        // An empty snap.
        var digit:Null<Int> = char == '~' ? 0 : Std.parseInt(char);
        if (digit == null) continue;
        if (digit == 0)
        {
          last = null;
          if (!inChord) cursor++;
          continue;
        }
        var data:Int = digit - 1;
        if (mirrored)
        {
          var side:Int = Std.int(data / ChartEditorState.STRUMLINE_SIZE) * ChartEditorState.STRUMLINE_SIZE;
          data = side + ChartEditorState.STRUMLINE_SIZE - 1 - (data - side);
        }
        if (data < ChartEditorState.STRUMLINE_SIZE)
        {
          hasPlayer = true;
        }
        else
        {
          hasOpponent = true;
        }
        var step:Int = cursor;
        last = null;
        // The same note twice in one bracket is still one note.
        if (!Lambda.exists(notes, note -> note.step == step && note.data == data))
        {
          last = {step: step, data: data, hold: 0};
          notes.push(last);
        }
        if (!inChord) cursor++;
      }
      // A bracket that is still being typed.
      if (inChord) cursor++;
    }
    if (notes.length == 0) return null;

    var length:Int = cursor;
    for (note in notes)
    {
      if (note.step + note.hold + 1 > length) length = note.step + note.hold + 1;
    }
    return {
      notes: notes,
      length: length,
      hasPlayer: hasPlayer,
      hasOpponent: hasOpponent
    };
  }

  /**
   * The pattern written in a comment, or `null` if it has none.
   */
  public function getPattern(comment:CommentData):Null<ChartEditorPattern>
  {
    var entry = parsed.get(comment);
    if (entry == null || entry.text != comment.text)
    {
      entry = {text: comment.text, pattern: parsePattern(comment.text)};
      parsed.set(comment, entry);
    }
    return entry.pattern;
  }

  /**
   * Put a comment's pattern on the song, starting at the comment and stepping by the snap it was written with.
   *
   * @return The placed pattern, or `null` if the comment has none.
   */
  public function placePattern(comment:CommentData):Null<ChartEditorPlacedPattern>
  {
    var pattern:Null<ChartEditorPattern> = getPattern(comment);
    if (pattern == null) return null;

    var quant:Int = comment.snap ?? state.noteSnapQuant;
    var ratio:Float = ChartEditorState.BASE_QUANT / (quant * 4 / Conductor.instance.timeSignatureDenominator);
    var startStep:Float = Math.round(Conductor.instance.getTimeInSteps(comment.time) / ratio) * ratio;

    var notes:Array<SongNoteData> = [];
    for (note in pattern.notes)
    {
      var time:Float = Conductor.instance.getStepTimeInMs(startStep + note.step * ratio);
      var length:Float = note.hold > 0 ? Conductor.instance.getStepTimeInMs(startStep + (note.step + note.hold) * ratio) - time : 0;
      notes.push(new SongNoteData(time, note.data, length, '', []));
    }

    return {
      comment: comment,
      pattern: pattern,
      notes: notes,
      stepMs: [for (i in 0...pattern.length + 1) Conductor.instance.getStepTimeInMs(startStep + i * ratio)],
      color: FlxColor.fromString(comment.color) ?? FlxColor.WHITE,
      startMs: Conductor.instance.getStepTimeInMs(startStep),
      lastMs: Conductor.instance.getStepTimeInMs(startStep + (pattern.length - 1) * ratio),
      endMs: Conductor.instance.getStepTimeInMs(startStep + pattern.length * ratio)
    };
  }

  /**
   * Work out which patterns are on screen and give each one its sprites.
   *
   * @param startMs The song time at the top of the view.
   * @param endMs The song time at the bottom of the view.
   */
  public function rebuild(startMs:Float, endMs:Float):Void
  {
    for (sprite in backs.members)
    {
      if (sprite != null) sprite.kill();
    }
    for (sprite in labels.members)
    {
      if (sprite != null) sprite.kill();
    }
    for (sprite in noteSprites.members)
    {
      if (sprite != null) sprite.kill();
    }
    for (sprite in holdSprites.members)
    {
      if (sprite != null) sprite.kill();
    }
    for (sprite in fills.members)
    {
      if (sprite != null) sprite.kill();
    }
    for (sprite in lines.members)
    {
      if (sprite != null) sprite.kill();
    }
    placedWaves.resize(0);
    placedFills.resize(0);
    placedLines.resize(0);
    placedHolds.resize(0);
    placed.resize(0);
    placedBacks.resize(0);
    placedLabels.resize(0);
    placedNotes.resize(0);

    var columns:Int = 0;
    for (comment in state.currentSongChartCommentData)
    {
      // A closed comment keeps its pattern to itself.
      if (comment.time > endMs || !state.commentItems.isExpanded(comment) || getPattern(comment) == null) continue;
      var entry:Null<ChartEditorPlacedPattern> = placePattern(comment);
      if (entry == null || entry.endMs < startMs || entry.startMs > endMs) continue;
      if (patternOpacity(entry) <= 0) continue;

      placed.push(entry);
      columns = Std.int(Math.max(columns, patternColumns(entry.pattern)));

      var back:FlxSprite = backs.recycle(buildRect);
      back.color = entry.color;
      placedBacks.push(back);

      var fill:FlxSprite = fills.recycle(buildRect);
      fill.color = ChartEditorThemeHandler.getGridBackingColor(state.currentTheme);
      placedFills.push(fill);

      // One line across the lane for every snap, running through its notes.
      var gridLines:Array<FlxSprite> = [];
      for (j in 0...entry.pattern.length)
      {
        var line:FlxSprite = lines.recycle(buildRect);
        line.color = ChartEditorThemeHandler.getGridLineColor(state.currentTheme);
        gridLines.push(line);
      }
      placedLines.push(gridLines);
      placedWaves.push(buildWaves(entry));

      var label:Null<FlxText> = null;
      if (entry.pattern.hasOpponent)
      {
        label = labels.recycle(buildLabel);
        label.text = entry.pattern.hasPlayer ? 'OPPONENT + PLAYER' : 'OPPONENT';
      }
      placedLabels.push(label);

      var sprites:Array<ChartEditorNoteSprite> = [];
      var holds:Array<Null<ChartEditorHoldNoteSprite>> = [];
      for (note in entry.notes)
      {
        var sprite:ChartEditorNoteSprite = noteSprites.recycle(buildNoteSprite);
        sprite.noteData = note;
        sprite.alpha = 1;
        sprites.push(sprite);

        var hold:Null<ChartEditorHoldNoteSprite> = null;
        if (note.length > 0)
        {
          hold = holdSprites.recycle(buildHoldSprite);
          hold.noteData = note;
          hold.noteDirection = note.getDirection();
          hold.setHeightDirectly(ChartEditorTimeScale.lengthToPixels(note.time, note.length, note.getStepLength()));
          hold.noteStyle = state.currentSongNoteStyle;
          hold.alpha = 1;
        }
        holds.push(hold);
      }
      placedNotes.push(sprites);
      placedHolds.push(holds);
    }

    laneWidth = columns > 0 ? columns * ChartEditorState.GRID_SIZE + LANE_GAP : 0;

    var gone:Array<CommentData> = [];
    for (comment in waveCache.keys())
    {
      if (!Lambda.exists(placed, entry -> entry.comment == comment)) gone.push(comment);
    }
    for (comment in gone)
    {
      var cached:Null<Array<ChartEditorPatternWave>> = waveCache.get(comment);
      if (cached != null)
      {
        for (wave in cached)
        {
          waves.remove(wave.sprite, true);
          wave.sprite.destroy();
        }
      }
      waveCache.remove(comment);
    }
  }

  /**
   * Build the waveforms that run under a pattern. They are kept until the pattern or the audio changes.
   */
  function buildWaves(entry:ChartEditorPlacedPattern):Array<ChartEditorPatternWave>
  {
    var result:Array<ChartEditorPatternWave> = [];
    var cached:Null<Array<ChartEditorPatternWave>> = waveCache.get(entry.comment);
    if (cached == null)
    {
      cached = [];
      waveCache.set(entry.comment, cached);
    }

    var firstPixels:Float = ChartEditorTimeScale.msToPixels(entry.stepMs[0]);
    var cell:Float = ChartEditorTimeScale.msToPixels(entry.stepMs[1]) - firstPixels;
    var top:Float = Math.ffloor(firstPixels - cell / 2);
    var bottom:Float = Math.fceil(ChartEditorTimeScale.msToPixels(entry.stepMs[entry.pattern.length]) - cell / 2);

    var baseColor:FlxColor = ChartEditorThemeHandler.getWaveformOverlayColor(state.currentTheme);
    var coreColor:FlxColor = ChartEditorThemeHandler.getWaveformCoreColor(state.currentTheme);

    for (opponent in [true, false])
    {
      if (opponent ? !entry.pattern.hasOpponent : !entry.pattern.hasPlayer) continue;

      var side:CharacterType = opponent ? CharacterType.DAD : CharacterType.BF;
      var source:Null<ChartEditorWaveformSprite> = null;
      for (member in state.audioWaveforms.members)
      {
        if (member != null && member.exists && member.iconId == side) source = member;
      }
      if (source == null || source.waveformData == null) continue;

      var wave:Null<ChartEditorPatternWave> = Lambda.find(cached, other -> other.opponent == opponent);
      if (wave == null)
      {
        var sprite:ChartEditorWaveformSprite = new ChartEditorWaveformSprite(state, null, source.iconId);
        sprite.waveformWidth = ChartEditorState.GRID_SIZE * ChartEditorState.STRUMLINE_SIZE;
        waves.add(sprite);
        wave = {
          sprite: sprite,
          opponent: opponent,
          top: 0,
          bottom: -1
        };
        cached.push(wave);
      }

      var sprite:ChartEditorWaveformSprite = wave.sprite;
      var stale:Bool = wave.top != top || wave.bottom != bottom || sprite.waveformData != source.waveformData
        || sprite.audioOffsetMs != source.audioOffsetMs || sprite.baseColor != baseColor || sprite.coreColor != coreColor;
      if (stale)
      {
        sprite.waveformData = source.waveformData;
        sprite.audioOffsetMs = source.audioOffsetMs;
        sprite.baseColor = baseColor;
        sprite.coreColor = coreColor;
        sprite.buildChunk(top, bottom);
        wave.top = top;
        wave.bottom = bottom;
      }
      result.push(wave);
    }
    return result;
  }

  /**
   * Move the sprites to where their patterns are on screen. Runs every frame, since the grid scrolls.
   */
  public function reposition():Void
  {
    var laneX:Float = ChartEditorCommentHandler.commentPanelX();
    var half:Float = ChartEditorState.GRID_SIZE / 2;
    for (i in 0...placed.length)
    {
      var entry:ChartEditorPlacedPattern = placed[i];
      var mixed:Bool = entry.pattern.hasPlayer && entry.pattern.hasOpponent;

      // Every snap gets a cell with its note in the middle.
      var columns:Int = patternColumns(entry.pattern);
      var length:Int = entry.pattern.length;
      var cell:Float = timeToScreenY(entry.stepMs[1]) - timeToScreenY(entry.stepMs[0]);
      var firstEdge:Float = timeToScreenY(entry.stepMs[0]) - cell / 2;
      var lastEdge:Float = timeToScreenY(entry.stepMs[length]) - cell / 2;
      var top:Float = Math.min(firstEdge, lastEdge);
      var width:Float = columns * ChartEditorState.GRID_SIZE;
      var height:Float = Math.abs(lastEdge - firstEdge);
      var opacity:Float = patternOpacity(entry);

      placeRect(placedBacks[i], laneX - FRAME_SIZE, top - FRAME_SIZE, width + FRAME_SIZE * 2, height + FRAME_SIZE * 2);
      placeRect(placedFills[i], laneX, top, width, height);
      placedBacks[i].alpha = opacity;
      placedFills[i].alpha = opacity;

      var gridLines:Array<FlxSprite> = placedLines[i];
      for (j in 0...length)
      {
        placeRect(gridLines[j], laneX, timeToScreenY(entry.stepMs[j]) - LINE_SIZE / 2, width, LINE_SIZE);
        gridLines[j].alpha = opacity * ChartEditorThemeHandler.getSnapLineAlpha(state.currentTheme, 1);
      }

      for (wave in placedWaves[i])
      {
        var waveColumn:Int = (mixed && !wave.opponent) ? ChartEditorState.STRUMLINE_SIZE : 0;
        wave.sprite.flipY = state.isViewDownscroll;
        wave.sprite.setPosition(laneX + waveColumn * ChartEditorState.GRID_SIZE, state.gridRangeScreenTop(wave.top, wave.top + wave.sprite.frameHeight));
        wave.sprite.alpha = opacity * ChartEditorThemeHandler.WAVEFORM_OVERLAY_ALPHA;
      }

      var label:Null<FlxText> = placedLabels[i];
      if (label != null)
      {
        label.setPosition(laneX - FRAME_SIZE, top - FRAME_SIZE - LABEL_HEIGHT);
        label.alpha = opacity;
      }

      var sprites:Array<ChartEditorNoteSprite> = placedNotes[i];
      for (j in 0...sprites.length)
      {
        var note:SongNoteData = entry.notes[j];
        var column:Int = mixed ? ChartEditorNoteUtil.noteDataToGridColumn(note.data) : note.data % ChartEditorState.STRUMLINE_SIZE;
        var noteX:Float = laneX + column * ChartEditorState.GRID_SIZE;
        var noteY:Float = timeToScreenY(note.time);
        sprites[j].setPosition(noteX, noteY - half);
        sprites[j].alpha = opacity;

        var hold:Null<ChartEditorHoldNoteSprite> = placedHolds[i][j];
        if (hold == null) continue;
        hold.alpha = opacity;
        // The tail starts at the middle of its note and runs the way the song scrolls.
        if (hold.flipY != state.isViewDownscroll)
        {
          hold.flipY = state.isViewDownscroll;
          hold.updateClipping();
        }
        hold.setPosition(noteX + half - hold.graphicWidth / 2 + hold.offset.x, state.isViewDownscroll ? noteY - hold.graphicHeight : noteY);
      }
    }
  }

  /**
   * How opaque a pattern is, based on how far it is from the view.
   */
  function patternOpacity(entry:ChartEditorPlacedPattern):Float
  {
    var firstY:Float = timeToScreenY(entry.stepMs[0]);
    var lastY:Float = timeToScreenY(entry.stepMs[entry.pattern.length]);
    var viewTop:Float = ChartEditorState.GRID_INITIAL_Y_POS;
    var viewBottom:Float = FlxG.height - ChartEditorState.PLAYBAR_HEIGHT;
    var fadeTop:Float = (Math.max(firstY, lastY) - viewTop) / ChartEditorCommentHandler.COMMENT_PANEL_FADE;
    var fadeBottom:Float = (viewBottom - Math.min(firstY, lastY)) / ChartEditorCommentHandler.COMMENT_PANEL_FADE;
    return Math.max(0, Math.min(1, Math.min(fadeTop, fadeBottom)));
  }

  function timeToScreenY(ms:Float):Float
  {
    return state.gridToScreenY(ChartEditorTimeScale.msToPixels(ms));
  }

  static function patternColumns(pattern:ChartEditorPattern):Int
  {
    return (pattern.hasPlayer && pattern.hasOpponent) ? ChartEditorState.STRUMLINE_SIZE * 2 : ChartEditorState.STRUMLINE_SIZE;
  }

  function buildRect():FlxSprite
  {
    var rect:FlxSprite = new FlxSprite();
    rect.makeGraphic(1, 1, FlxColor.WHITE);
    return rect;
  }

  static function placeRect(rect:FlxSprite, x:Float, y:Float, width:Float, height:Float):Void
  {
    rect.setGraphicSize(width, height);
    rect.updateHitbox();
    rect.setPosition(x, y);
  }

  function buildLabel():FlxText
  {
    var label:FlxText = new FlxText(0, 0, 0, '', 14);
    label.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 14, FlxColor.RED, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    return label;
  }

  function buildHoldSprite():ChartEditorHoldNoteSprite
  {
    return new ChartEditorHoldNoteSprite(state);
  }

  function buildNoteSprite():ChartEditorNoteSprite
  {
    return new ChartEditorNoteSprite(state, true);
  }
}
#end
