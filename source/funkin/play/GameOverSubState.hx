package funkin.play;

import flixel.util.typeLimit.NextState;
import funkin.ui.freeplay.charselect.PlayableCharacter;
import flixel.FlxState;
import funkin.data.freeplay.player.PlayerRegistry;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import flixel.util.typeLimit.NextState;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.util.HapticUtil;
import funkin.audio.FunkinSound;
import funkin.assets.Assets;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AssetPath;
import funkin.graphics.FunkinSprite;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.ui.freeplay.FreeplayState;
import funkin.ui.MusicBeatSubState;
import funkin.ui.story.StoryMenuState;
import funkin.ui.transition.Transition;
import funkin.util.MathUtil;
import flixel.util.typeLimit.NextState;
import funkin.effects.RetroCameraFade;
import flixel.math.FlxPoint;
import funkin.util.TouchUtil;
import funkin.gamepad.GamepadLEDHandler;
#if FEATURE_MOBILE_ADVERTISEMENTS
import funkin.util.mobile.AdMobUtil;
#end

/**
 * A substate which renders over the PlayState when the player dies.
 * Displays the player death animation, plays the music, and handles restarting the song.
 *
 * The newest implementation uses a substate, which prevents having to reload the song and stage each reset.
 */
@:nullSafety
class GameOverSubState extends MusicBeatSubState
{
  /**
   * The currently active GameOverSubState.
   * There should be only one GameOverSubState in existence at a time, we can use a singleton.
   */
  public static var instance:Null<GameOverSubState> = null;

  /**
   * Which alternate animation on the character to use.
   * You can set this via script.
   * For example, playing a different animation when BF dies in Week 4
   * or Pico dies in Weekend 1.
   */
  public static var animationSuffix:String = '';

  /**
   * Which alternate game over music to use.
   * You can set this via script.
   * For example, the bf-pixel script sets this to `-pixel`
   * and the 2hot script sets this to `-explode`.
   */
  public static var musicSuffix:String = '';

  /**
   * Which alternate "blue ball" sound effect to use.
   */
  public static var blueBallSuffix:String = '';

  public static function queryAssets(type:AssetType, playerCharacterId:String):Array<AssetPath>
  {
    final prefix:String = 'gameplay/playable-characters/${playerCharacterId}/game-over/';
    final results:Array<AssetPath> = [];

    for (asset in Assets.listInPath(prefix, type))
    {
      final fileName:String = asset.fileBareName;
      if (fileName.startsWith('game-over') || fileName.startsWith('loss-sfx'))
      {
        results.pushUnique(asset);
      }
    }

    return results;
  }

  static var blueballed:Bool = false;

  /**
   * The boyfriend character.
   */
  var boyfriend:Null<BaseCharacter> = null;

  /**
   * If this instance is a "fakeout death".
   */
  var isFakeout:Bool;

  /**
   * The invisible object in the scene which the camera focuses on.
   */
  var cameraFollowPoint:FlxObject;

  /**
   * The music playing in the background of the state.
   */
  var gameOverMusic:Null<FunkinSound> = null;

  /**
   * The sound effect playing for this state.
   */
  var gameOverSfx:Null<FunkinSound> = null;

  /**
   * Whether the player has confirmed and prepared to restart the level or to go back to the freeplay menu.
   * This means the animation and transition have already started.
   */
  var isEnding:Bool = false;

  /**
   * Whether the death music is on its first loop.
   */
  var isStarting:Bool = true;

  var isChartingMode:Bool = false;
  var mustNotExit:Bool = false;
  var transparent:Bool;
  var confirmTimer:FlxTimer;

  static final CAMERA_ZOOM_DURATION:Float = 0.5;

  /**
   * Returns true when a game-over suffix contains `pixel` as a complete suffix token.
   */
  static function hasPixelSuffix(suffix:String):Bool
  {
    if (suffix == null || suffix.length == 0) return false;

    var normalized:String = suffix.toLowerCase();
    var parts:Array<String> = normalized.split('-');
    return parts.indexOf('pixel') >= 0;
  }

  /**
   * Whether this game-over should use RetroCameraFade for its restart transition.
   */
  inline function usesPixelGameOverTransition():Bool
  {
    return hasPixelSuffix(musicSuffix) || hasPixelSuffix(animationSuffix);
  }

  var targetCameraZoom:Float = 1.0;
  var canInput:Bool = false;

  public function new(params:GameOverParams)
  {
    super();

    @:nullSafety(Off) // oh for real
    {
      transIn = null;
      transOut = null;
    }

    this.isChartingMode = params?.isChartingMode ?? false;
    transparent = params.transparent;

    isFakeout = FlxG.random.bool((1 / 4096) * 100);

    cameraFollowPoint = new FlxObject(0, 0, 1, 1);
    confirmTimer = new FlxTimer();
  }

  /**
   * The PlayState that this GameOverSubState is displaying on top of.
   */
  public var parentPlayState:Null<PlayState>;

  /**
   * Reset the game over configuration to the default.
   */
  public static function reset():Void
  {
    animationSuffix = '';
    musicSuffix = '';
    blueBallSuffix = '';
    blueballed = false;
  }

  override public function create():Void
  {
    if (instance != null)
    {
      FlxG.log.warn('WARNING: GameOverSubState instance already exists. This should not happen.');
    }
    instance = this;

    super.create();

    parentPlayState = cast _parentState;

    if (parentPlayState != null)
    {
      cameraFollowPoint.x = parentPlayState.cameraFollowPoint.x;
      cameraFollowPoint.y = parentPlayState.cameraFollowPoint.y;
    }

    //
    // Set up the visuals
    //

    // Add a black background to the screen.
    var bg:FunkinSprite = new FunkinSprite().makeSolidColor(FlxG.width * 2, FlxG.height * 2, FlxColor.BLACK);
    // We make this transparent so that we can see the stage underneath during debugging,
    // but it's normally opaque.
    bg.alpha = transparent ? 0.25 : 1.0;
    bg.scrollFactor.set();
    bg.screenCenter();
    add(bg);

    // Pluck Boyfriend from the PlayState and place him (in the same position) in the GameOverSubState.
    // We can then play the character's `firstDeath` animation.
    if ((parentPlayState?.isMinimalMode ?? true))
    {
    }
    else
    {
      boyfriend = parentPlayState?.currentStage?.getBoyfriend(true);
      if (boyfriend != null)
      {
        boyfriend.canPlayOtherAnims = true;
        boyfriend.isDead = true;
        add(boyfriend);
        boyfriend.resetCharacter(false);
      }
    }

    setCameraTarget();

    //
    // Set up the audio
    //

    // The conductor now represents the BPM of the game over music.
    Conductor.instance.update(0);

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, goBack);
    #end

    HapticUtil.vibrate(0, Constants.DEFAULT_VIBRATION_DURATION);

    #if FEATURE_GAMEPAD_LED
    final color:FlxColor = FlxColor.fromRGBFloat(1, 0, 0);
    GamepadLEDHandler.instance.setLEDColor(color);
    #end

    // Allow input a second later to prevent accidental gameover skips.
    new FlxTimer().start(1, function(tmr:FlxTimer)
    {
      canInput = true;
    });
  }

  function setCameraTarget():Void
  {
    if (parentPlayState == null || parentPlayState.isMinimalMode || boyfriend == null) return;

    // Assign a camera follow point to the boyfriend's position.
    cameraFollowPoint = new FlxObject(parentPlayState.cameraFollowPoint.x, parentPlayState.cameraFollowPoint.y, 1, 1);
    cameraFollowPoint.x = boyfriend.cameraFocusPoint.x;
    cameraFollowPoint.y = boyfriend.cameraFocusPoint.y;

    @:privateAccess
    {
      var cameraOffsets:Array<Float> = boyfriend.characterCameraOffsets;
      cameraFollowPoint.x -= Std.int(cameraOffsets[0]);
      cameraFollowPoint.y -= Std.int(cameraOffsets[1]);

      cameraFollowPoint.x -= Std.int((parentPlayState?.currentStage?._data?.characters?.bf?.cameraOffsets ?? [0, 0])[0]);
      cameraFollowPoint.y -= Std.int((parentPlayState?.currentStage?._data?.characters?.bf?.cameraOffsets ?? [0, 0])[1]);
    }

    var offsets:Array<Float> = boyfriend.getDeathCameraOffsets();
    cameraFollowPoint.x += offsets[0];
    cameraFollowPoint.y += offsets[1];
    add(cameraFollowPoint);

    @:nullSafety(Off)
    FlxG.camera.target = null;
    FlxG.camera.follow(cameraFollowPoint, LOCKON, Constants.DEFAULT_CAMERA_FOLLOW_RATE / 2);
    targetCameraZoom = (parentPlayState?.currentStage?.camZoom ?? 1.0) * boyfriend.getDeathCameraZoom();
  }

  /**
   * Forcibly reset the camera zoom level to that of the current stage.
   * This prevents camera zoom events from adversely affecting the game over state.
   */
  public function resetCameraZoom():Void
  {
    // Apply camera zoom level from stage data.
    FlxG.camera.zoom = parentPlayState?.currentStage?.camZoom ?? 1.0;
  }

  var hasStartedAnimation:Bool = false;

  override function update(elapsed:Float):Void
  {
    if (!hasStartedAnimation)
    {
      hasStartedAnimation = true;

      if (!isFakeout)
      {
        // Play the "blue balled" sound. May play a variant if one has been assigned.
        playBlueBalledSFX();

        if (gameOverSfx != null)
        {
          // Destroy when finished.
          gameOverSfx.onComplete = destroyGameOverSfx;
        }
      }

      if (boyfriend != null && !(parentPlayState?.isMinimalMode ?? false))
      {
        if (boyfriend.hasAnimation('fakeoutDeath') && isFakeout)
        {
          boyfriend.playAnimation('fakeoutDeath', true, false);
        }
        else
        {
          boyfriend.playAnimation(
            'firstDeath' + animationSuffix,
            true,
            false
          ); // ignoreOther is set to FALSE since you WANT to be able to mash and confirm game over!
        }
      }
    }

    // Smoothly lerp the camera
    FlxG.camera.zoom = MathUtil.smoothLerpPrecision(FlxG.camera.zoom, targetCameraZoom, elapsed, CAMERA_ZOOM_DURATION);

    if (!mustNotExit #if mobile && canInput #end) updateInputs(elapsed);

    if (gameOverMusic != null && gameOverMusic.playing)
    {
      // Match the conductor to the music.
      // This enables the stepHit and beatHit events.
      Conductor.instance.update(gameOverMusic.time);
    }
    else if (boyfriend != null)
    {
      if ((parentPlayState?.isMinimalMode ?? true))
      {
        // Do nothing?
      }
      else
      {
        // Music hasn't started yet.

        if (boyfriend.getDeathQuote() != null)
        {
          if (boyfriend.getCurrentAnimation().startsWith('firstDeath') && boyfriend.isAnimationFinished() && !hasPlayedDeathQuote)
          {
            hasPlayedDeathQuote = true;
            playDeathQuote();
          }
        }
        else
        {
          // Start music at normal volume once the initial death animation finishes.
          if (boyfriend.getCurrentAnimation().startsWith('firstDeath') && boyfriend.isAnimationFinished())
          {
            startDeathMusic(1.0, false);
            boyfriend.playAnimation('deathLoop' + animationSuffix);
          }
        }
      }
    }

    // Start death music before firstDeath gets replaced
    super.update(elapsed);
  }

  /**
   * Handle user inputs.
   * @param elapsed Time elapsed since last frame.
   */
  function updateInputs(elapsed:Float):Void
  {
    // Restart the level when pressing the assigned key.
    // You can mash the key to restart faster.
    if ((controls.ACCEPT_P #if mobile || (TouchUtil.pressAction() && !TouchUtil.overlaps(backButton)) #end))
    {
      if (blueballed) blueballed = false;
      confirmDeath();
    }

    if (controls.BACK_P) goBack();
  }

  var deathQuoteSound:Null<FunkinSound> = null;

  function playDeathQuote():Void
  {
    if (isEnding) return;
    if (boyfriend == null) return;
    if (parentPlayState == null) return;

    var deathQuote:Null<String> = boyfriend.getDeathQuote();
    if (deathQuote == null) return;

    if (deathQuoteSound != null)
    {
      deathQuoteSound.stop();
      deathQuoteSound = null;
    }

    // Start music at lower volume
    startDeathMusic(0.2, false);
    boyfriend.playAnimation('deathLoop' + animationSuffix);
    deathQuoteSound = FunkinSound.playSoundOnce(Paths.sound(deathQuote), {
      onComplete: () ->
      {
        // Once the quote ends, fade in the game over music.
        if (!isEnding && gameOverMusic != null)
        {
          gameOverMusic.fadeIn(4, 0.2, 1);
        }
      }
    });
  }

  /**
   * Do behavior which occurs when you confirm and move to restart the level.
   */
  function confirmDeath():Void
  {
    if (!isEnding)
    {
      isEnding = true;

      // Stop death quotes immediately.
      hasPlayedDeathQuote = true;
      if (deathQuoteSound != null)
      {
        deathQuoteSound.stop();
        deathQuoteSound = null;
      }

      startDeathMusic(1.0, true); // isEnding changes this function's behavior.

      final color:FlxColor = FlxColor.fromRGBFloat(0, 1, 0);
      GamepadLEDHandler.instance.setLEDColor(color);

      if ((parentPlayState?.isMinimalMode ?? true) || boyfriend == null)
      {
      }
      else
      {
        boyfriend.playAnimation('deathConfirm' + animationSuffix, true);
      }

      // confirm music length divided by 7000
      // this is here so mods with longer confirm sounds don't have it cut off!!!
      final FADE_TIMER:Float = (gameOverMusic?.length ?? 0) / 7000;

      // After the animation finishes...
      confirmTimer.start(FADE_TIMER, function(tmr:FlxTimer)
      {
        // ...fade out the graphics.
        if (usesPixelGameOverTransition())
        {
          RetroCameraFade.fadeToBlack(FlxG.camera, 10, 2);
        }
        else
        {
          FlxG.camera.fade(FlxColor.BLACK, 2, false, null, true);
        }

        confirmTimer.start(2, _ ->
        {
          FlxG.camera.filters = [];
          resetPlaying(usesPixelGameOverTransition());
        });
      });
    }
    else
    {
      resetPlaying(usesPixelGameOverTransition());

      if (confirmTimer != null)
      {
        confirmTimer.cancel();
        confirmTimer.destroy();
      }
    }
  }

  /**
   * Get's ready to restart the song.
   * @param pixel If the transition should be pixelated or not.
   */
  public function resetPlaying(pixel:Bool = false):Void
  {
    mustNotExit = true;

    #if FEATURE_MOBILE_ADVERTISEMENTS
    if (AdMobUtil.PLAYING_COUNTER >= AdMobUtil.MAX_BEFORE_AD)
    {
      AdMobUtil.loadInterstitial(function():Void
      {
        AdMobUtil.PLAYING_COUNTER = 0;
        resetPlaying(pixel);
      });
      return;
    }
    #end

    // Close the GameOverSubState.
    if (pixel) RetroCameraFade.fadeBlack(FlxG.camera, 10, 1);
    else
      FlxG.camera.fade(FlxColor.BLACK, 1, true, null, true);
    if (parentPlayState != null) parentPlayState.needsReset = true;

    if ((parentPlayState?.isMinimalMode ?? true) || boyfriend == null)
    {
    }
    else
    {
      // Readd Boyfriend to the stage.
      boyfriend.isDead = false;
      remove(boyfriend);
      parentPlayState?.currentStage?.addCharacter(boyfriend, BF);
    }

    // Stop playing the music.
    gameOverMusic.stop();

    // Snap reset the camera which may have changed because of the player character data.
    resetCameraZoom();

    // Close the substate.
    close();
  }

  override public function onFocusLost():Void
  {
    super.onFocusLost();
    if (Preferences.autoPause)
    {
      gameOverSfx?.pause();
      gameOverMusic?.pause();
      RetroCameraFade.pauseFade(FlxG.camera);
      FlxG.camera.followActive = false;
      FlxG.camera.fxActive = false;
      confirmTimer.active = false;
      if (boyfriend != null) boyfriend.active = false;
    }
  }

  override public function onFocus():Void
  {
    super.onFocus();
    if (Preferences.autoPause)
    {
      gameOverSfx?.resume();
      gameOverMusic?.resume();
      RetroCameraFade.resumeFade(FlxG.camera);
      FlxG.camera.followActive = true;
      FlxG.camera.fxActive = true;
      confirmTimer.active = true;
      if (boyfriend != null) boyfriend.active = true;
    }
  }

  override public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    super.dispatchEvent(event, false);

    ScriptEventDispatcher.callEvent(boyfriend, event);

    if (finish) event.finish();
  }

  /**
   * Rather than hardcoding stuff, we look for the presence of a music file
   * with the given suffix, and strip it down until we find one that's valid.
   */
  function resolveMusicPath(suffix:String, starting:Bool = false, ending:Bool = false):Null<AssetPath>
  {
    var soundName:String = 'game-over' + suffix;
    var basePath:String = getDeathAudioPath(soundName + '/' + soundName);

    if (ending)
    {
      basePath += '-end';
    }
    else if (starting)
    {
      basePath += '-start';
    }

    var musicAssetPath:AssetPath = Paths.music(basePath).audio();
    var musicPath:String = musicAssetPath.toString();
    var musicSuffix:String = suffix;
    trace('Checking path: $musicPath');
    while (!Assets.exists(musicPath) && musicSuffix.length > 0)
    {
      musicSuffix = musicSuffix.split('-').slice(0, -1).join('-');
      musicAssetPath = Paths.music(basePath + musicSuffix).audio();
      musicPath = musicAssetPath.toString();
      trace('Checking path: $musicPath');
    }
    if (!Assets.exists(musicPath))
    {
      // wtf is this crap
      if (suffix.length > 0)
      {
        var newSuffix:String = suffix.split('-').slice(0, -1).join('-');
        return resolveMusicPath(newSuffix, starting, ending);
      }

      FlxG.log.error(
        '[GAMEOVER] Could not find game over music (expected path "${funkin.assets.Paths.music(basePath, null, false).toString()}" based on suffix "$musicSuffix")!'
      );
      return null;
    }
    trace('Resolved music path: ' + musicPath);
    return musicAssetPath;
  }

  /**
   * Starts the death music at the appropriate volume.
   * @param startingVolume The initial volume for the music.
   * @param force Whether or not to force the music to restart.
   */
  public function startDeathMusic(startingVolume:Float = 1, force:Bool = false):Void
  {
    var musicPath:Null<AssetPath> = resolveMusicPath(musicSuffix, isStarting, isEnding);
    var onComplete:Void->Void = () -> {};

    if (gameOverSfx != null && isEnding) destroyGameOverSfx();

    if (isStarting)
    {
      if (musicPath == null)
      {
        // Looked for starting music and didn't find it. Use middle music instead.
        isStarting = false;
        musicPath = resolveMusicPath(musicSuffix, isStarting, isEnding);
      }
      else
      {
        onComplete = () ->
        {
          isStarting = false;
          // We need to force to ensure that the non-starting music plays.
          startDeathMusic(1.0, true);
        };
      }
    }

    if (musicPath == null)
    {
      return;
    }
    else if (gameOverMusic == null || !gameOverMusic.playing || force)
    {
      if (gameOverMusic != null) gameOverMusic.stop();

      gameOverMusic = FunkinSound.loadSound(musicPath, {
        stream: true
      });
      if (gameOverMusic == null) return;

      gameOverMusic.volume = startingVolume;
      gameOverMusic.looped = !(isEnding || isStarting);
      gameOverMusic.onComplete = onComplete;
      gameOverMusic.play();
    }
    else
    {
      @:privateAccess
      trace('Music already playing! ${gameOverMusic?._label}');
    }
  }

  /**
   * Pressing BACK from the Game Over screen should return the player to the Story/Freeplay menu as appropriate.
   */
  public function goBack():Void
  {
    if (!blueballed || isEnding) return;
    isEnding = true;
    blueballed = false;
    if (parentPlayState != null) parentPlayState.deathCounter = 0;
    // PlayState.seenCutscene = false; // old thing...
    if (gameOverMusic != null) gameOverMusic.stop();

    // Stop death quotes immediately.
    hasPlayedDeathQuote = true;
    if (deathQuoteSound != null)
    {
      deathQuoteSound.stop();
      deathQuoteSound = null;
    }

    if (isChartingMode)
    {
      this.close();
      if (FlxG.sound.music != null) FlxG.sound.music.pause(); // Don't reset song position!
      if (parentPlayState != null) parentPlayState.close(); // This only works because PlayState is a substate!
      parentPlayState = null;
      return;
    }
    else
    {
      var wasStoryMode:Bool = PlayStatePlaylist.isStoryMode;
      var freeplayParams:FreeplayStateParams = {
        forceSkipIntro: true
      };
      var targetState:NextState = (PlayStatePlaylist.isStoryMode) ? () -> new StoryMenuState() : () -> FreeplayState.build(freeplayParams);
      var assetQuery = (PlayStatePlaylist.isStoryMode) ? StoryMenuState.queryAssets : FreeplayState.queryAssets.bind(
        _,
        freeplayParams,
        FreeplayState.rememberedCharacterId
      );

      if (PlayStatePlaylist.isStoryMode)
      {
        PlayStatePlaylist.reset();
      }

      var stickerPackId:String = parentPlayState?.resolveStickerPackId() ?? Constants.DEFAULT_STICKER_PACK;

      Transition.switchState(targetState, {
        assetQuery: assetQuery,
        transition: Sticker(stickerPackId),
        shouldStopMusic: true,
        shouldPurgeCache: wasStoryMode
      });
    }
  }

  /**
   * Play the sound effect that occurs when
   * boyfriend's testicles get utterly annihilated.
   */
  public function playBlueBalledSFX():Void
  {
    blueballed = true;

    final soundPath:AssetPath = Paths.sound(getDeathAudioPath('loss-sfx' + blueBallSuffix));
    if (Assets.exists(soundPath.toString()))
    {
      gameOverSfx = FunkinSound.playSoundOnce(soundPath);
    }
    else
    {
      FlxG.log.error('[GAMEOVER] Could not find blue balled SFX at path ($soundPath)!');
    }
  }

  function getDeathAudioPath(location:String):String
  {
    final playerID:String = PlayerRegistry.instance.getCharacterOwnerId(boyfriend?.characterId) ?? 'bf';

    final audioPath:String = 'gameplay/playable-characters/$playerID/game-over/$location';
    return Paths.formatRelative(audioPath, 'gameplay/playable-characters/$playerID/game-over', Constants.EXT_SOUND);
  }

  /**
   * Destroy the Death Sound Effect used in this instance.
   * Used to clean up memory.
   */
  public function destroyGameOverSfx():Void
  {
    if (gameOverSfx != null)
    {
      gameOverSfx.destroy();
      gameOverSfx = null;
    }
  }

  var hasPlayedDeathQuote:Bool = false;

  override public function destroy():Void
  {
    super.destroy();
    if (gameOverMusic != null)
    {
      gameOverMusic.stop();
      gameOverMusic = null;
    }
    blueballed = false;
    instance = null;
  }

  override public function toString():String
  {
    return 'GameOverSubState';
  }
}

/**
 * Parameters used to instantiate a GameOverSubState.
 */
typedef GameOverParams =
{
  var isChartingMode:Bool;
  var transparent:Bool;
}
