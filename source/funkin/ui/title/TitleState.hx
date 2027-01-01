package funkin.ui.title;

import flixel.group.FlxGroup;
import flixel.input.gamepad.FlxGamepad;
import funkin.ui.FullScreenScaleMode;
import flixel.math.FlxPoint;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxDirectionFlags;
import flixel.util.FlxTimer;
import funkin.util.HapticUtil;
import funkin.graphics.shaders.ColorSwap;
import funkin.graphics.FunkinSprite;
import funkin.ui.MusicBeatState;
import funkin.audio.FunkinSound;
import funkin.ui.AtlasText;
// import openfl.Assets;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
#if FEATURE_NEWGROUNDS
import funkin.api.newgrounds.Medals;
#end
#if FEATURE_TOUCH_CONTROLS
import funkin.util.TouchUtil;
import funkin.util.SwipeUtil;
#end
//
// ~PATHS~
//
import funkin.assets.Assets;
import funkin.assets.ValidatedPaths as Paths;
import funkin.assets.Paths.AssetPath;

class TitleState extends MusicBeatState
{
  /**
   * Only play the credits once per session.
   */
  public static var initialized:Bool = false;

  var blackScreen:FunkinSprite;
  var credGroup:FlxGroup;
  var textGroup:FlxGroup;
  var ngSpr:FunkinSprite;
  var curWacky:Array<String> = [];
  var lastBeat:Int = 0;
  var swagShader:ColorSwap;

  /**
   * Return a list of all AssetPaths that this state depends on to load.
   * @param type The type of assets to retrieve.
   * @return A list of asset paths.
   */
  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    var results = [];

    switch (type)
    {
      case IMAGE:
        results.append([
          Paths.image('ui/title/gf-dance-title'),

          Paths.image('ui/title/newgrounds-logo-animated'),
          Paths.image('ui/title/newgrounds-logo-classic'),
          Paths.image('ui/title/newgrounds-logo'),
          Paths.animateAtlas('ui/title/logo-bumpin').image()
        ]);

        #if mobile
        results.append(Paths.animateAtlas('ui/title/title-screen-text-mobile').image());
        #else
        results.append(Paths.animateAtlas('ui/title/title-screen-text').image());
        #end

      case XML:
        results.append([
          Paths.xml('ui/title/gf-dance-title')
        ]);

      case MUSIC:
        results.append([
          Paths.music('ui/main-menu/freaky-menu').audio(),
          Paths.music('ui/title/girlfriends-ringtone').audio()
        ]);

      case JSON:
        results.append([
          Paths.music('ui/main-menu/freaky-menu').metadata(),
          Paths.music('ui/title/girlfriends-ringtone').metadata(),
          Paths.animateAtlas('ui/title/logo-bumpin').json()
        ]);
        #if mobile
        results.append(Paths.animateAtlas('ui/title/title-screen-text-mobile').json());
        #else
        results.append(Paths.animateAtlas('ui/title/title-screen-text').json());
        #end

      case TEXT:
        results.append([Paths.txt('ui/title/intro-text')]);

      default:
    }

    return results;
  }

  override public function create():Void
  {
    super.create();
    swagShader = new ColorSwap();

    curWacky = FlxG.random.getObject(getIntroTextShit());

    if (!initialized)
    {
      new FlxTimer().start(1, (tmr:FlxTimer) ->
      {
        startIntro();
      });
    }
    else
    {
      startIntro();
    }
  }

  var logoBl:FunkinSprite;
  var gfDance:FunkinSprite;
  var danceLeft:Bool = false;
  var titleText:FunkinSprite;
  #if FEATURE_VIDEO_PLAYBACK
  var attractTimer:FlxTimer;
  #end

  function startIntro():Void
  {
    if (!initialized || FlxG.sound.music == null) playMenuMusic();

    persistentUpdate = true;

    var bg:FunkinSprite = new FunkinSprite(-1).makeSolidColor(FlxG.width + 2, FlxG.height, FlxColor.BLACK);
    bg.screenCenter();
    add(bg);

    logoBl = new FunkinSprite(-150 + (FullScreenScaleMode.gameCutoutSize.x / 2.5), -100).loadTextureAtlas('ui/title/logo-bumpin', {
      cacheOnLoad: true
    });
    logoBl.anim.addByFrameLabel('bump', 'logo bumpin', 24);
    logoBl.animation.play('bump');
    logoBl.shader = swagShader.shader;
    logoBl.updateHitbox();

    gfDance = new FunkinSprite((FlxG.width * 0.4) + FullScreenScaleMode.gameCutoutSize.x / 2.5, FlxG.height * 0.07);
    gfDance.frames = Assets.getSparrowAtlas(Paths.image('ui/title/gf-dance-title'));
    gfDance.animation.addByIndices('danceLeft', 'gfDance', [
      30,
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14
    ], "", 24, false);
    gfDance.animation.addByIndices('danceRight', 'gfDance', [
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29
    ], "", 24, false);

    gfDance.shader = swagShader.shader;

    add(logoBl);
    add(gfDance);

    var titleTextPath:String = 'ui/title/title-screen-text' #if mobile + '-mobile' #end;

    // On mobile, the text is shifted more to the left to center it properly.
    titleText = new FunkinSprite(
      #if mobile 50 #else 100 #end + (FullScreenScaleMode.gameCutoutSize.x / 2),
      FlxG.height * 0.8
    ).loadTextureAtlas(titleTextPath, {
      cacheOnLoad: true
    });
    titleText.anim.addByFrameLabel('idle', "Idle", 24);
    titleText.anim.addByFrameLabel('press', "Confirm", 24);
    titleText.animation.play('idle');
    titleText.updateHitbox();
    titleText.shader = swagShader.shader;

    add(titleText);

    if (!initialized) // Fix an issue where returning to the credits would play a black screen.
    {
      credGroup = new FlxGroup();
      add(credGroup);
    }

    textGroup = new FlxGroup();

    blackScreen = bg.clone();

    ngSpr = new FunkinSprite(0, FlxG.height * 0.52);

    if (FlxG.random.bool(1))
    {
      ngSpr.loadGraphic(Paths.image('ui/title/newgrounds-logo-classic').toFlxGraphicAsset());
    }
    else if (FlxG.random.bool(30))
    {
      ngSpr.loadGraphic(Paths.image('ui/title/newgrounds-logo-animated').toFlxGraphicAsset(), true, 600);
      ngSpr.animation.add('idle', [0, 1], 4);
      ngSpr.animation.play('idle');
      ngSpr.setGraphicSize(Std.int(ngSpr.width * 0.55));
      ngSpr.y += 25;
    }
    else
    {
      ngSpr.loadGraphic(Paths.image('ui/title/newgrounds-logo').toFlxGraphicAsset());
      ngSpr.setGraphicSize(Std.int(ngSpr.width * 0.8));
    }

    ngSpr.visible = false;
    if (credGroup != null)
    {
      credGroup.add(blackScreen);
      credGroup.add(ngSpr);
      credGroup.add(textGroup);
    }

    ngSpr.updateHitbox();
    ngSpr.screenCenter(X);

    FlxG.mouse.visible = false;

    if (initialized)
    {
      skipIntro();
    }
    else
    {
      initialized = true;
    }

    #if FEATURE_VIDEO_PLAYBACK
    trace('Opening Attract state in ${Constants.TITLE_ATTRACT_DELAY} seconds...');
    attractTimer = new FlxTimer().start(Constants.TITLE_ATTRACT_DELAY, (_:FlxTimer) -> moveToAttract());
    #end
  }

  /**
   * After sitting on the title screen for a while, transition to the attract screen.
   */
  function moveToAttract():Void
  {
    FlxG.sound.music.fadeOut(2.0, 0);
    FlxG.camera.fade(FlxColor.BLACK, 2.0, false, function()
    {
      Transition.switchState(() -> new AttractState(), {
        assetQuery: AttractState.queryAssets,
        transition: TransitionType.BlackScreen(FadeType.Fade(FadeDirection.North), FadeType.Fade(FadeDirection.South)),
        shouldPurgeCache: false
      });
    });
  }

  function playMenuMusic():Void
  {
    var shouldFadeIn:Bool = (FlxG.sound.music == null);
    // Load music. Includes logic to handle BPM changes.
    FunkinSound.playMusicTrack(funkin.assets.Paths.music('ui/main-menu/freaky-menu'), {
      volume: 0.0,
      overrideExisting: true,
      forceRestart: false,
      // Continue playing this music between states, until a different music track gets played.
      persist: true,
      stream: true
    });
    // Fade from 0.0 to 1 over 4 seconds
    if (shouldFadeIn) FlxG.sound.music.fadeIn(4.0, 0.0, 1.0);
  }

  function getIntroTextShit():Array<Array<String>>
  {
    var fullText:String = Assets.getText(Paths.txt('ui/title/intro-text'));

    // Split into lines and remove empty lines
    var firstArray:Array<String> = fullText.split('\n').filter(function(s:String) return s != '');
    var swagGoodArray:Array<Array<String>> = [];

    for (i in firstArray)
    {
      swagGoodArray.push(i.split('--'));
    }

    if (swagGoodArray.length == 0)
    {
      trace('ERROR: No intro text found in ui/title/intro-text.txt.');
      swagGoodArray.push(['no intro text', 'check your console']);
    }

    return swagGoodArray;
  }

  var transitioning:Bool = false;

  static final WINDOW_MOVE_INTERVAL:Float = 1.0 / 60.0;

  var windowWobblePosition:FlxPoint;
  var windowMoveTimer:Float = 0;

  override function update(elapsed:Float):Void
  {
    FlxG.bitmapLog.add(FlxG.camera.buffer);

    #if (desktop || android)
    // Pressing BACK on the title screen should close the game.
    // This lets you exit without leaving fullscreen mode.
    // Only applicable on desktop and Android.
    if (#if android FlxG.android.justReleased.BACK || #end controls.BACK_P)
    {
      openfl.Lib.application.window.close();
    }
    #end

    Conductor.instance.update();

    funkin.input.Cursor.hide();

    if (FlxG.keys.justPressed.Y)
    {
      if (windowWobblePosition == null) windowWobblePosition = FlxPoint.get();
      windowWobblePosition.set(FlxG.stage.window.x, FlxG.stage.window.y);
      FlxTween.cancelTweensOf(windowWobblePosition);
      windowMoveTimer = 0;

      FlxTween.tween(windowWobblePosition, {
        x: windowWobblePosition.x + 300
      }, 1.4, {
        ease: FlxEase.quadInOut,
        type: PINGPONG,
        startDelay: 0.35
      });
      FlxTween.tween(windowWobblePosition, {
        y: windowWobblePosition.y + 100
      }, 0.7, {
        ease: FlxEase.quadInOut,
        type: PINGPONG
      });
    }

    if (windowWobblePosition != null)
    {
      windowMoveTimer += elapsed;
      while (windowMoveTimer >= WINDOW_MOVE_INTERVAL)
      {
        windowMoveTimer -= WINDOW_MOVE_INTERVAL;
        FlxG.stage.window.x = Std.int(windowWobblePosition.x);
        FlxG.stage.window.y = Std.int(windowWobblePosition.y);
      }
    }

    if (FlxG.sound.music != null) Conductor.instance.update(FlxG.sound.music.time);

    // do controls.PAUSE | controls.ACCEPT instead?
    var pressedEnter:Bool = FlxG.keys.justPressed.ENTER #if FEATURE_TOUCH_CONTROLS || (TouchUtil.justReleased && !SwipeUtil.justSwipedAny) #end;

    var gamepad:FlxGamepad = FlxG.gamepads.lastActive;

    if (gamepad != null)
    {
      if (gamepad.justPressed.START || gamepad.justPressed.ACCEPT) pressedEnter = true;
    }

    // If you spam Enter, we should skip the transition.
    if (pressedEnter && transitioning && skippedIntro)
    {
      moveToMainMenu(true);
    }

    if (pressedEnter && !transitioning && skippedIntro)
    {
      if (FlxG.sound.music != null) FlxG.sound.music.onComplete = null;
      titleText.animation.play('press');
      FlxG.camera.flash(FlxColor.WHITE, 1);
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/confirm-menu'), {
        volume: 0.7
      });
      transitioning = true;

      #if FEATURE_HAPTICS
      HapticUtil.vibrate(0.1, 0.5, 0.5);
      #end

      #if FEATURE_NEWGROUNDS
      // Award the "Start Game" medal.
      Medals.award(Medal.StartGame);
      funkin.api.newgrounds.Events.logStartGame();
      #end

      new FlxTimer().start(2, function(tmr:FlxTimer)
      {
        moveToMainMenu();
      });
    }
    if (pressedEnter && !skippedIntro && initialized) skipIntro();

    if ((FlxG.sound.music?.volume ?? 1.0) < 0.8 && initialized)
    {
      FlxG.sound.music.volume += 0.5 * elapsed;
    }

    // TODO: Maybe use the dxdy method for swiping instead.
    if (controls.UI_LEFT #if FEATURE_TOUCH_CONTROLS || SwipeUtil.justSwipedLeft #end) swagShader.update(-elapsed * 0.1);
    if (controls.UI_RIGHT #if FEATURE_TOUCH_CONTROLS || SwipeUtil.justSwipedRight #end) swagShader.update(elapsed * 0.1);
    if (!cheatActive && skippedIntro) cheatCodeShit();
    super.update(elapsed);
  }

  function moveToMainMenu(?force:Bool = false):Void
  {
    #if FEATURE_VIDEO_PLAYBACK
    if (attractTimer != null)
    {
      attractTimer.cancel();
      attractTimer = null;
    }
    #end

    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: (BlackScreen(force ? None : Fade(North), Fade(South))),
    });
  }

  override function draw()
  {
    super.draw();
  }

  var cheatArray:Array<Int> = [
    0x0001,
    0x0010,
    0x0001,
    0x0010,
    0x0100,
    0x1000,
    0x0100,
    0x1000
  ];
  var curCheatPos:Int = 0;
  var cheatActive:Bool = false;

  function cheatCodeShit():Void
  {
    if (controls.NOTE_DOWN_P || controls.UI_DOWN_P #if FEATURE_TOUCH_CONTROLS || SwipeUtil.justSwipedUp #end) codePress(FlxDirectionFlags.DOWN.toInt());
    if (controls.NOTE_UP_P || controls.UI_UP_P #if FEATURE_TOUCH_CONTROLS || SwipeUtil.justSwipedDown #end) codePress(FlxDirectionFlags.UP.toInt());
    if (controls.NOTE_LEFT_P || controls.UI_LEFT_P #if FEATURE_TOUCH_CONTROLS || SwipeUtil.justSwipedLeft #end) codePress(FlxDirectionFlags.LEFT.toInt());
    if (controls.NOTE_RIGHT_P || controls.UI_RIGHT_P #if FEATURE_TOUCH_CONTROLS || SwipeUtil.justSwipedRight #end) codePress(FlxDirectionFlags.RIGHT.toInt());
  }

  function codePress(input:Int):Void
  {
    if (input == cheatArray[curCheatPos])
    {
      curCheatPos += 1;
      if (curCheatPos >= cheatArray.length) startCheat();
    }
    else
      curCheatPos = 0;
  }

  function startCheat():Void
  {
    cheatActive = true;

    FunkinSound.playMusicTrack(Paths.music('ui/title/girlfriends-ringtone'), {
      volume: 0.0,
      overrideExisting: true,
      forceRestart: true,
      stream: true
    });

    FlxG.sound.music.fadeIn(4.0, 0.0, 1.0);

    FlxG.camera.flash(FlxColor.WHITE, 1);
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/confirm-menu'), {
      volume: 0.7
    });

    #if FEATURE_VIDEO_PLAYBACK
    // Stop the attract timer so you can listen to the whole song!
    attractTimer.cancel();
    #end
  }

  function createCoolText(textArray:Array<String>):Void
  {
    if (credGroup == null || textGroup == null) return;

    for (i in 0...textArray.length)
    {
      var money:AtlasText = new AtlasText(0, 0, textArray[i], AtlasFont.BOLD);
      money.screenCenter(X);
      money.y += (i * 60) + 200;
      // credGroup.add(money);
      textGroup.add(money);
    }
  }

  function addMoreText(text:String):Void
  {
    if (credGroup == null || textGroup == null) return;

    HapticUtil.vibrate();

    var coolText:AtlasText = new AtlasText(0, 0, text.trim(), AtlasFont.BOLD);
    coolText.screenCenter(X);
    coolText.y += (textGroup.length * 60) + 200;
    textGroup.add(coolText);
  }

  function deleteCoolText():Void
  {
    if (credGroup == null || textGroup == null) return;

    while (textGroup.members.length > 0)
    {
      // credGroup.remove(textGroup.members[0], true);
      textGroup.remove(textGroup.members[0], true);
    }
  }

  var isRainbow:Bool = false;
  var skippedIntro:Bool = false;

  override function beatHit():Bool
  {
    // super.beatHit() returns false if a module cancelled the event.
    if (!super.beatHit()) return false;

    if (!skippedIntro)
    {
      // FlxG.log.add(Conductor.instance.currentBeat);
      // if the user is draggin the window some beats will
      // be missed so this is just to compensate
      if (Conductor.instance.currentBeat > lastBeat)
      {
        // TODO: Why does it perform ALL the previous steps each beat?
        for (i in lastBeat...Conductor.instance.currentBeat)
        {
          switch (i + 1)
          {
            case 1:
              createCoolText(['The', 'Funkin Crew Inc']);
            case 3:
              addMoreText('presents');
            case 4:
              deleteCoolText();
            case 5:
              createCoolText(['In association', 'with']);
            case 7:
              addMoreText('newgrounds');
              if (ngSpr != null) ngSpr.visible = true;
            case 8:
              deleteCoolText();
              if (ngSpr != null) ngSpr.visible = false;
            case 9:
              createCoolText([curWacky[0]]);
            case 11:
              addMoreText(curWacky[1]);
            case 12:
              deleteCoolText();
            case 13:
              addMoreText('Friday');
            case 14:
              // easter egg for when the game is trending with the wrong spelling
              // the random intro text would be "trending--only on x"

              if (curWacky[0] == "trending") addMoreText('Nigth');
              else
                addMoreText('Night');
            case 15:
              addMoreText('Funkin');
            case 16:
              skipIntro();
          }
        }
      }
      lastBeat = Conductor.instance.currentBeat;
    }

    if (skippedIntro)
    {
      if (cheatActive && Conductor.instance.currentBeat % 2 == 0) swagShader.update(0.125);

      if (logoBl != null && logoBl.animation != null) logoBl.animation.play('bump', true);

      danceLeft = !danceLeft;

      if (gfDance != null && gfDance.animation != null)
      {
        if (danceLeft) gfDance.animation.play('danceRight');
        else
          gfDance.animation.play('danceLeft');
      }
    }

    return true;
  }

  function skipIntro():Void
  {
    if (!skippedIntro)
    {
      remove(ngSpr);

      FlxG.camera.flash(FlxColor.WHITE, initialized ? 1 : 4);

      if (credGroup != null) remove(credGroup);
      skippedIntro = true;
    }
  }
}
