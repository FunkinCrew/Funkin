package funkin.ui.debug.charting.components.playbar;

#if FEATURE_CHART_EDITOR
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.util.FlxGradient;
import haxe.ui.themes.ThemeManager;
import haxe.ui.components.Label;
import haxe.ui.containers.Absolute;
import haxe.ui.containers.HBox;

/**
 * The mixer bar above the bottom bar of the chart editor, which allows adjusting the gain of each channel.
 */
@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorPlaybarMixer extends Absolute
{
  public static final INSTRUMENTAL:Int = 0;
  public static final VOCALS_PLAYER:Int = 1;
  public static final VOCALS_OPPONENT:Int = 2;
  public static final HITSOUND_PLAYER:Int = 3;
  public static final HITSOUND_OPPONENT:Int = 4;

  public static final MIN_DB:Float = -24.0;
  public static final MAX_DB:Float = 24.0;
  static final STEP_DB:Float = 0.5;

  /**
   * The height of the bar. The playhead slider overlaps the bottom 8 pixels.
   */
  public static final HEIGHT:Int = 62;

  static final STRIP_HEIGHT:Int = 24;
  static final STRIP_PADDING:Int = 4;
  static final STRIP_SPACING:Int = 3;
  static final STRIP_GAP:Int = 3;
  static final INST_TAG_WIDTH:Int = 30;
  static final ROW_TAG_WIDTH:Int = 28;
  static final READOUT_WIDTH:Int = 58;
  static final STEP_BUTTON_WIDTH:Int = 14;
  static final STEP_BUTTON_HEIGHT:Int = 18;

  /**
   * How long an arrow key is held before it starts repeating, and how often it repeats after that.
   */
  static final KEY_REPEAT_DELAY:Float = 0.4;
  static final KEY_REPEAT_INTERVAL:Float = 0.06;

  /**
   * How many steps Shift + Left/Right moves, for 3 dB at a time.
   */
  static final COARSE_STEPS:Int = 6;
  static final INST_STRIP_WIDTH:Int = 220;

  /**
   * The gap between the instrumental's backing and the vocals' backing.
   */
  static final BACKING_GAP:Int = 12;
  static final PANEL_PADDING:Int = 6;

  static final CHANNEL_NAMES:Array<String> = [
    'Instrumental',
    'Player Vocals',
    'Opponent Vocals',
    'Player Hitsounds',
    'Opponent Hitsounds'
  ];


  var editorState:ChartEditorState;
  var strips:Array<HBox> = [];
  var faders:Array<ChartEditorMixerFader> = [];
  var readouts:Array<Label> = [];
  var readoutStyles:Array<String> = [];

  /**
   * The VOX and HIT labels, one per row, to the left of the lanes.
   */
  var rowTags:Array<HBox> = [];

  /**
   * The step button being held down, which keeps stepping until it is let go.
   */
  var heldStepChannel:Int = -1;

  var heldStepDirection:Int = 0;
  var heldStepTimer:Float = 0.0;
  var heldStepCount:Int = 0;

  /**
   * The gradients behind the instrumental strip and the vocal strips. Added to the state just under the mixer.
   */
  public var backings:Array<FlxSprite> = [];

  var backingColor:Null<FlxColor> = null;

  /**
   * The channel the arrow keys move, or -1 when none has focus.
   */
  var focusedChannel:Int = -1;

  var keyRepeatTimer:Float = 0.0;

  /**
   * Whether a strip has focus, so the editor should leave Left/Right alone.
   */
  public var hasArrowFocus(get, never):Bool;

  function get_hasArrowFocus():Bool
  {
    return focusedChannel >= 0 && !hidden;
  }

  public function new(editorState:ChartEditorState)
  {
    super();
    this.editorState = editorState;
    styleNames = 'playbarMixer';
    height = HEIGHT;

    for (channel in 0...CHANNEL_NAMES.length) buildStrip(channel);
    rowTags.push(buildTagBox('VOX', ROW_TAG_WIDTH, 'right'));
    rowTags.push(buildTagBox('HIT', ROW_TAG_WIDTH, 'right'));
    for (tag in rowTags) addComponent(tag);
    for (_ in 0...2) backings.push(new FlxSprite());

    syncFromState();
    reposition();
  }

  function buildStrip(channel:Int):Void
  {
    var strip:HBox = new HBox();
    strip.styleNames = 'playbarMixerStrip';
    strip.height = STRIP_HEIGHT;
    strip.tooltip = '${CHANNEL_NAMES[channel]} gain for this song.\nRight click or double click to reset.';

    // The lane strips are labelled by row instead, to leave their faders more room.
    if (channel == INSTRUMENTAL) strip.addComponent(buildTagBox('INST', INST_TAG_WIDTH, 'left'));

    var fader:ChartEditorMixerFader = new ChartEditorMixerFader(MIN_DB, MAX_DB, STEP_DB);
    fader.verticalAlign = 'center';
    fader.onValueChanged = db -> editorState.setMixerGain(channel, db);
    fader.onGrabbed = () -> focusChannel(channel);

    strip.addComponent(buildStepButton(channel, fader, -1));
    strip.addComponent(fader);
    strip.addComponent(buildStepButton(channel, fader, 1));

    var readout:Label = new Label();
    readout.styleNames = 'playbarMixerReadout';
    readout.width = READOUT_WIDTH;
    readout.textAlign = 'right';
    readout.verticalAlign = 'center';
    strip.addComponent(readout);

    strips.push(strip);
    faders.push(fader);
    readouts.push(readout);
    readoutStyles.push('');
    addComponent(strip);
  }

  /**
   * A label in a box as tall as a strip, so the text is centered on the row.
   */
  function buildTagBox(text:String, boxWidth:Int, align:String):HBox
  {
    var box:HBox = new HBox();
    box.width = boxWidth;
    box.height = STRIP_HEIGHT;
    box.styleNames = 'playbarMixerTagBox';
    var tag:Label = new Label();
    tag.text = text;
    tag.styleNames = 'playbarMixerTag';
    tag.verticalAlign = 'center';
    tag.horizontalAlign = align;
    box.addComponent(tag);
    return box;
  }

  function buildStepButton(channel:Int, fader:ChartEditorMixerFader, direction:Int):ChartEditorMixerStepButton
  {
    var button:ChartEditorMixerStepButton = new ChartEditorMixerStepButton(direction > 0, STEP_BUTTON_WIDTH, STEP_BUTTON_HEIGHT);
    button.verticalAlign = 'center';
    button.onPressed = () ->
    {
      focusChannel(channel);
      fader.stepBy(direction);
      // Holding it keeps stepping, faster the longer it is held.
      heldStepChannel = channel;
      heldStepDirection = direction;
      heldStepTimer = KEY_REPEAT_DELAY;
      heldStepCount = 0;
    };
    return button;
  }

  /**
   * Give a strip keyboard focus, so Left/Right step its fader.
   */
  function focusChannel(channel:Int):Void
  {
    if (focusedChannel == channel) return;
    if (focusedChannel >= 0) strips[focusedChannel].styleNames = 'playbarMixerStrip';
    focusedChannel = channel;
    if (channel >= 0) strips[channel].styleNames = 'playbarMixerStripFocused';
  }

  /**
   * Keep stepping while a step button is held, and step the focused fader with Left/Right.
   * Focus is let go on Escape or a click outside the bar.
   */
  public function handleInput(elapsed:Float):Void
  {
    handleHeldStep(elapsed);

    if (focusedChannel < 0) return;
    if (hidden || FlxG.keys.justPressed.ESCAPE || (FlxG.mouse.justPressed && !hitTest(FlxG.mouse.viewX, FlxG.mouse.viewY)))
    {
      focusChannel(-1);
      return;
    }

    var direction:Int = 0;
    if (FlxG.keys.pressed.LEFT && !FlxG.keys.pressed.RIGHT) direction = -1;
    else if (FlxG.keys.pressed.RIGHT && !FlxG.keys.pressed.LEFT) direction = 1;
    if (direction == 0) return;

    var steps:Int = direction * (FlxG.keys.pressed.SHIFT ? COARSE_STEPS : 1);
    if (FlxG.keys.justPressed.LEFT || FlxG.keys.justPressed.RIGHT)
    {
      keyRepeatTimer = KEY_REPEAT_DELAY;
      faders[focusedChannel].stepBy(steps);
      return;
    }

    keyRepeatTimer -= elapsed;
    if (keyRepeatTimer > 0) return;
    keyRepeatTimer += KEY_REPEAT_INTERVAL;
    faders[focusedChannel].stepBy(steps);
  }

  function handleHeldStep(elapsed:Float):Void
  {
    if (heldStepChannel < 0) return;
    if (!FlxG.mouse.pressed || hidden)
    {
      heldStepChannel = -1;
      return;
    }
    heldStepTimer -= elapsed;
    if (heldStepTimer > 0) return;
    heldStepCount++;
    heldStepTimer += heldStepCount > 10 ? KEY_REPEAT_INTERVAL / 2 : KEY_REPEAT_INTERVAL;
    faders[heldStepChannel].stepBy(heldStepDirection);
  }

  /**
   * Put the faders and readouts back in sync with the gains.
   */
  public function syncFromState():Void
  {
    for (channel in 0...faders.length)
    {
      var db:Float = editorState.mixerGainsDb[channel];
      var muted:Bool = isChannelMuted(channel);
      faders[channel].faderValue = db;
      faders[channel].muted = muted;
      var text:String = formatDb(db);
      if (readouts[channel].text != text) readouts[channel].text = text;
      var style:String = muted ? 'playbarMixerReadoutMuted' : (db > 0 ? 'playbarMixerReadoutBoost' : (db < 0 ? 'playbarMixerReadoutCut' : 'playbarMixerReadout'));
      if (readoutStyles[channel] != style)
      {
        readoutStyles[channel] = style;
        readouts[channel].styleNames = style;
      }
    }
  }

  /**
   * Line the strips up with the note lanes, and the bar with the bottom of the screen.
   */
  public function reposition():Void
  {
    var laneWidth:Float = ChartEditorState.GRID_SIZE * ChartEditorState.STRUMLINE_SIZE;
    var opponentX:Float = editorState.buttonSelectOpponent?.x ?? ChartEditorState.GRID_X_POS;
    var playerX:Float = editorState.buttonSelectPlayer?.x ?? (opponentX + laneWidth);
    var gridLeft:Float = Math.min(opponentX, playerX);
    var gridRight:Float = Math.max(opponentX, playerX) + laneWidth;
    var rowTop:Array<Float> = [STRIP_GAP, STRIP_GAP * 2 + STRIP_HEIGHT];

    // The row labels sit over the measure numbers, and the instrumental to the left of them, centered between the two rows.
    var rowTagX:Float = gridLeft - ROW_TAG_WIDTH - 4;
    var lanesBackingX:Float = rowTagX - PANEL_PADDING;
    var instX:Float = lanesBackingX - BACKING_GAP - PANEL_PADDING - INST_STRIP_WIDTH;

    // Only as wide as the strips, so it follows the grid instead of spanning the screen.
    var panelX:Float = Math.max(0, instX - PANEL_PADDING);
    var panelWidth:Float = Math.min(FlxG.width, gridRight + PANEL_PADDING) - panelX;
    if (width != panelWidth) width = panelWidth;
    x = panelX;
    y = FlxG.height - ChartEditorState.PLAYBAR_BASE_HEIGHT - HEIGHT;

    placeStrip(VOCALS_OPPONENT, opponentX + 2 - panelX, rowTop[0], laneWidth - 4);
    placeStrip(HITSOUND_OPPONENT, opponentX + 2 - panelX, rowTop[1], laneWidth - 4);
    placeStrip(VOCALS_PLAYER, playerX + 2 - panelX, rowTop[0], laneWidth - 4);
    placeStrip(HITSOUND_PLAYER, playerX + 2 - panelX, rowTop[1], laneWidth - 4);
    placeStrip(INSTRUMENTAL, instX - panelX, (rowTop[0] + rowTop[1]) / 2, INST_STRIP_WIDTH);
    for (row in 0...rowTags.length)
    {
      if (rowTags[row].left != rowTagX - panelX) rowTags[row].left = rowTagX - panelX;
      if (rowTags[row].top != rowTop[row]) rowTags[row].top = rowTop[row];
    }

    // The instrumental and the vocals each get their own backing, with a gap between them.
    refreshBackingGraphic();
    placeBacking(backings[0], instX - PANEL_PADDING, INST_STRIP_WIDTH + PANEL_PADDING * 2);
    placeBacking(backings[1], lanesBackingX, gridRight + PANEL_PADDING - lanesBackingX);
  }

  /**
   * Show or hide the mixer, along with its backings.
   */
  public function setShown(shown:Bool):Void
  {
    hidden = !shown;
    for (backing in backings) backing.visible = shown;
    if (!shown) focusChannel(-1);
  }

  function placeBacking(backing:FlxSprite, x:Float, w:Float):Void
  {
    backing.setGraphicSize(Std.int(Math.max(w, 1)), HEIGHT);
    backing.updateHitbox();
    backing.x = x;
    backing.y = FlxG.height - ChartEditorState.PLAYBAR_BASE_HEIGHT - HEIGHT;
  }

  /**
   * Refresh the backing gradient behind the instrumental and vocal strips, in case the theme changed.
   */
  function refreshBackingGraphic():Void
  {
    var color:FlxColor = themeBackgroundColor();
    if (backingColor == color) return;
    backingColor = color;
    var top:FlxColor = color;
    top.alpha = 0;
    var bottom:FlxColor = color;
    bottom.alpha = 240;
    var pixels = FlxGradient.createGradientBitmapData(1, HEIGHT, [top, bottom]);
    for (backing in backings) backing.loadGraphic(pixels);
  }

  static function themeBackgroundColor():FlxColor
  {
    var value:Null<String> = @:privateAccess ThemeManager.instance.currentThemeVars.get('solid-background-color');
    var color:Null<FlxColor> = value == null ? null : FlxColor.fromString(value);
    return color ?? FlxColor.fromRGB(48, 48, 48);
  }

  override public function destroy():Void
  {
    for (backing in backings) backing.destroy();
    backings = [];
    super.destroy();
  }

  function placeStrip(channel:Int, x:Float, y:Float, stripWidth:Float):Void
  {
    var strip:HBox = strips[channel];
    if (strip.width != stripWidth) strip.width = stripWidth;
    if (strip.left != x) strip.left = x;
    if (strip.top != y) strip.top = y;
    // The instrumental has a tag as well, and each part after the first has a gap before it. Two pixels for the strip's border.
    var tagSpace:Float = channel == INSTRUMENTAL ? INST_TAG_WIDTH + STRIP_SPACING : 0;
    var faderWidth:Float = stripWidth - tagSpace - READOUT_WIDTH - STEP_BUTTON_WIDTH * 2 - STRIP_SPACING * 3 - STRIP_PADDING * 2 - 2;
    faders[channel].setFaderWidth(Math.max(faderWidth, 16));
  }

  function isChannelMuted(channel:Int):Bool
  {
    if (channel == INSTRUMENTAL) return editorState.instrumentalMuted;
    if (channel == VOCALS_PLAYER) return editorState.playerVocalsMuted;
    if (channel == VOCALS_OPPONENT) return editorState.opponentVocalsMuted;
    return editorState.hitsoundsMuted;
  }

  /**
   * Format a gain like Audacity does, such as `+3.5 dB`, `0.0 dB` or `-12.0 dB`.
   */
  public static function formatDb(db:Float):String
  {
    var tenths:Int = Math.round(db * 10);
    var abs:Int = tenths < 0 ? -tenths : tenths;
    var sign:String = tenths > 0 ? '+' : (tenths < 0 ? '-' : '');
    return '$sign${Std.int(abs / 10)}.${abs % 10} dB';
  }
}
#end
