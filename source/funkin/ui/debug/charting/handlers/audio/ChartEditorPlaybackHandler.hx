package funkin.ui.debug.charting.handlers.audio;

#if FEATURE_CHART_EDITOR
import flixel.util.FlxTimer;
import funkin.assets.ValidatedPaths as Paths;
import funkin.audio.FunkinSound;
import funkin.audio.VoicesGroup;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.song.SongDataUtils;
import funkin.data.song.SongData.SongNoteData;
import funkin.graphics.FunkinSprite;
import funkin.play.PlayState;
import funkin.play.notes.NoteSprite;
import funkin.ui.debug.charting.components.playbar.ChartEditorPlaybarMixer;
import funkin.modding.events.ScriptEvent;
import funkin.util.Constants;
import funkin.util.MathUtil;

using Lambda;

@:access(funkin.ui.debug.charting.ChartEditorState)
@:access(funkin.audio.VoicesGroup)
class ChartEditorPlaybackHandler
{
  /**
   * Turn the theme music on or off, fading it back in if it should be playing.
   */
  public static function setThemeMusicEnabled(state:ChartEditorState, value:Bool):Void
  {
    state.shouldPlayWelcomeMusic = value;
    if (!state.welcomeMusic.active || !state.shouldPlayWelcomeMusic)
    {
      state.fadeInWelcomeMusic(ChartEditorState.WELCOME_MUSIC_FADE_IN_DELAY, ChartEditorState.WELCOME_MUSIC_FADE_IN_DURATION);
    }
  }

  public static function setupWelcomeMusic(state:ChartEditorState)
  {
    state.welcomeMusic.loadAudio(Paths.music('ui/editors/chart-editor/artistic-expression').audio().toFlxSoundAsset());
    FlxG.sound.list.add(state.welcomeMusic);
    FlxG.sound.defaultSoundGroup.add(state.welcomeMusic);
    state.welcomeMusic.looped = true;
  }

  public static function fadeInWelcomeMusic(state:ChartEditorState, extraWait:Float = 0, fadeInTime:Float = 5):Void
  {
    if (!state.shouldPlayWelcomeMusic)
    {
      state.stopWelcomeMusic();
      return;
    }

    if ((state.audioInstTrack != null && state.audioInstTrack.isPlaying) || state.audioVocalTrackGroup.playing) return;

    if (state.welcomeMusic.isPlaying) return;

    if (!state.welcomeMusic.exists) state.setupWelcomeMusic();

    if (state.bgMusicTimer != null) state.bgMusicTimer.cancel();
    state.bgMusicTimer = new FlxTimer().start(extraWait, (_) ->
    {
      if (state.shouldPlayWelcomeMusic)
      {
        state.welcomeMusic.play();
        state.welcomeMusic.fadeIn(fadeInTime, 0, 1.0);
      }
      // Cleanup.
      if (state.bgMusicTimer != null)
      {
        state.bgMusicTimer.cancel();
        state.bgMusicTimer = null;
      }
    });
  }

  public static function stopWelcomeMusic(state:ChartEditorState):Void
  {
    if (state.bgMusicTimer != null)
    {
      state.bgMusicTimer.cancel();
      state.bgMusicTimer = null;
    }
    state.welcomeMusic.pause();
  }

  /**
   * Handle syncronizing the conductor with the music playback.
   */
  public static function handleMusicPlayback(state:ChartEditorState, elapsed:Float):Void
  {
    if (state.audioInstTrack != null)
    {
      // This normally gets called by FlxG.sound.update()
      // but we handle instrumental updates manually to prevent FlxG.sound.music.update()
      // from being called twice when we move to the PlayState.
      state.audioInstTrack.update(elapsed);

      state.audioVocalTrackGroup.updatePending(state.audioInstTrack.playbackTime, state.audioInstTrack.isPlaying);

      if
        ((!state.audioInstTrack.isPlaying || (state.audioVocalTrackGroup.length > 0 && !state.audioVocalTrackGroup.playing))
          && state.currentScrollEase != state.scrollPositionInPixels
        ) state.easeSongToScrollPosition(state.currentScrollEase);
    }

    if ((state.audioInstTrack != null && state.audioInstTrack.isPlaying) || state.audioVocalTrackGroup.playing)
    {
      state.currentScrollEase = state.scrollPositionInPixels;

      if (FlxG.keys.pressed.ALT && !FlxG.keys.pressed.CONTROL)
      {
        // If middle mouse panning during song playback, we move ONLY the playhead, without scrolling. Neat!

        var oldSongPosition:Float = Conductor.instance.songPosition + Conductor.instance.instrumentalOffset;
        state.updateSongTime();
        state.handleMusicPositionUpdate(oldSongPosition, Conductor.instance.songPosition + Conductor.instance.instrumentalOffset);
        resyncVocals(state);
        // Move the playhead.
        state.playheadPositionInPixels =
          ChartEditorTimeScale.stepToPixels(Conductor.instance.currentStepTime + Conductor.instance.instrumentalOffsetSteps)
          - state.scrollPositionInPixels;

        // We don't move the song to scroll position, or update the note sprites.
      }
      else
      {
        // Else, move the entire view.
        var oldSongPosition:Float = Conductor.instance.songPosition + Conductor.instance.instrumentalOffset;
        state.updateSongTime();
        state.handleMusicPositionUpdate(oldSongPosition, Conductor.instance.songPosition + Conductor.instance.instrumentalOffset);
        resyncVocals(state);

        // We need time in fractional steps here to allow the song to actually play.
        // Also account for a potentially offset playhead.
        state.scrollPositionInPixels =
          ChartEditorTimeScale.stepToPixels(Conductor.instance.currentStepTime + Conductor.instance.instrumentalOffsetSteps)
          - state.playheadPositionInPixels;

        // DO NOT move song to scroll position here specifically.

        // We need to update the note sprites.
        state.noteDisplayDirty = true;

        // Update the note preview viewport box.
        state.setNotePreviewViewportBounds(state.calculateNotePreviewViewportBounds());
      }
    }

    var previewing:Bool = state.altInstrumentalPreviewId != null;
    if (FlxG.keys.justPressed.SPACE && !(state.isHaxeUIDialogOpen || (state.isHaxeUIFocused && !previewing)))
    {
      state.toggleAudioPlayback();
    }
  }

  static function resyncVocals(state:ChartEditorState):Void
  {
    if (state.audioInstTrack.playbackTime < 0) return;
    var group:VoicesGroup = state.audioVocalTrackGroup;
    var instTime:Float = state.audioInstTrack.time;

    function drifted(voices:Null<flixel.group.FlxGroup.FlxTypedGroup<FunkinSound>>,
      offset:Float):Bool
    {
      if (voices == null) return false;
      var expected:Float = instTime - offset;
      for (voice in voices.members)
      {
        if (voice == null || !voice.alive) continue;
        // Still waiting to start, or already finished.
        if (expected < 0 || (voice.length > 0 && expected > voice.length)) continue;
        if (Math.abs(voice.time - expected) > 100) return true;
      }
      return false;
    }

    if (drifted(group.playerVoices, group.playerVoicesOffset) || drifted(group.opponentVoices, group.opponentVoicesOffset))
    {
      group.time = instTime;
    }
  }

  /**
   * Step the playback speed, staying on whole tenths between 0.1x and 2x.
   */
  public static function changePlaybackSpeed(state:ChartEditorState, amount:Float):Void
  {
    // The slider runs from 0 to 100 for 0x to 2x.
    var currentRate:Float = state.menubarItemPlaybackSpeed.pos / 50.0;
    var newRate:Float = Math.round((currentRate + amount) * 10) / 10;
    state.setPlaybackSpeed(newRate.clamp(0.1, 2.0));
  }

  /**
   * Set the playback speed from code, moving the slider to match.
   */
  public static function setPlaybackSpeed(state:ChartEditorState, rate:Float):Void
  {
    state.menubarItemPlaybackSpeed.pos = rate * 50.0;
    state.applyPlaybackSpeed(rate);
  }

  public static function applyPlaybackSpeed(state:ChartEditorState, rate:Float):Void
  {
    if (state.audioInstTrack != null) state.audioInstTrack.pitch = rate;
    state.audioVocalTrackGroup.pitch = rate;
    var rateDisplay:Float = Std.int(rate * 100) / 100; // Round to 2 decimal places.
    state.menubarLabelPlaybackSpeed.text = 'Playback Speed - ${rateDisplay}x';
    if (state.playbarSpeed != null) state.playbarSpeed.text = 'Speed: ${rateDisplay}x';
  }

  /**
   * The song time at the playhead.
   */
  static function playheadSongMs(state:ChartEditorState):Float
  {
    var playing:Bool = (state.audioInstTrack != null && state.audioInstTrack.isPlaying) || state.audioVocalTrackGroup.playing;
    if (playing) return Conductor.instance.songPosition + Conductor.instance.instrumentalOffset;
    return ChartEditorTimeScale.pixelsToMs(state.scrollPositionInPixels + state.playheadPositionInPixels);
  }

  /**
   * Show the ghost playheads where Scroll Velocity events have moved the notes at the receptors to.
   */
  public static function handleGhostPlayhead(state:ChartEditorState):Void
  {
    var songMs:Float = playheadSongMs(state);
    var playerMs:Float = ChartEditorTimeScale.visualTime(songMs);
    var opponentMs:Float = ChartEditorTimeScale.visualTime(songMs, true);
    var playerShown:Bool = ghostShown(state, songMs, playerMs);
    var opponentShown:Bool = ghostShown(state, songMs, opponentMs);
    var shared:Bool = playerShown && opponentShown && Math.abs(playerMs - opponentMs) <= 0.5;
    var sideWidth:Float = ChartEditorState.GRID_SIZE * ChartEditorState.STRUMLINE_SIZE;

    state.gridGhostPlayhead.visible = playerShown;
    if (playerShown)
    {
      var opponentPart:Null<flixel.FlxSprite> = state.gridGhostPlayheadOpponentPart;
      if (opponentPart != null) opponentPart.visible = shared;
      var eventPart:Null<flixel.FlxSprite> = state.gridGhostPlayheadEventPart;
      if (eventPart != null) eventPart.visible = shared;
      placeGhost(state.gridGhostPlayhead, state.gridGhostPlayheadText, state, playerMs, shared ? 0 : sideWidth);
    }

    state.gridGhostPlayheadOpponent.visible = opponentShown && !shared;
    if (opponentShown && !shared) placeGhost(state.gridGhostPlayheadOpponent, state.gridGhostPlayheadOpponentText, state, opponentMs, 0);
  }

  /**
   * Whether a strumline's receptors are far enough from the real playhead to need a ghost.
   */
  static function ghostShown(state:ChartEditorState, songMs:Float, visualMs:Float):Bool
  {
    if (Math.abs(visualMs - songMs) <= 0.5) return false;
    return Math.abs(
      ChartEditorTimeScale.msToPixels(visualMs) - (state.scrollPositionInPixels + state.playheadPositionInPixels)
    ) >= ChartEditorState.PLAYHEAD_HEIGHT;
  }

  static function placeGhost(ghost:flixel.group.FlxSpriteGroup,
    text:Null<flixel.text.FlxText>,
    state:ChartEditorState,
    visualMs:Float,
    textX:Float):Void
  {
    ghost.y = state.gridToScreenY(ChartEditorTimeScale.msToPixels(visualMs));
    if (text == null) return;
    text.x = ghost.x + textX;
    var label:String = flixel.util.FlxStringUtil.formatTime(
      Math.max(-state.countdownLengthInMs, visualMs - Conductor.instance.instrumentalOffset) / Constants.MS_PER_SEC,
      true
    );
    if (text.text != label) text.text = label;
  }

  /**
   * Show what each strumline can see on the grid, if enabled.
   */
  public static function handlePlayerView(state:ChartEditorState):Void
  {
    if (!state.showPlayerView)
    {
      for (sprite in state.gridColumnViews) sprite.visible = false;
      for (edge in state.gridColumnViewEdges) edge.visible = false;
      return;
    }

    var songMs:Float = playheadSongMs(state);
    var columnWidth:Float = ChartEditorState.GRID_SIZE;
    var gridX:Float = state.gridTiledSprite?.x ?? ChartEditorState.GRID_X_POS;
    var downscroll:Bool = Preferences.downscroll;
    var strumlineOffsetY:Float = 0;
    if (downscroll)
    {
      var style:Null<funkin.play.notes.notestyle.NoteStyle> = funkin.data.notestyle.NoteStyleRegistry.instance.fetchEntry(state.currentSongNoteStyle);
      strumlineOffsetY = style?.getStrumlineOffsets()[1] ?? 0;
    }

    for (side in 0...2)
    {
      var opponent:Bool = side == 1;
      var sideX:Float = opponent ? gridX : gridX + columnWidth * ChartEditorState.STRUMLINE_SIZE;
      var sideMs:Float = ChartEditorTimeScale.visualTime(songMs, opponent);
      for (column in 0...ChartEditorState.STRUMLINE_SIZE)
      {
        var index:Int = side * ChartEditorState.STRUMLINE_SIZE + column;
        var visualMs:Float = ChartEditorTimeScale.columnIsShared(opponent, column) ? sideMs : ChartEditorTimeScale.visualTime(songMs, opponent, column);
        placeView(
          state,
          state.gridColumnViews[index],
          state.gridColumnViewEdges[index],
          sideX + columnWidth * column,
          columnWidth,
          songMs,
          visualMs,
          ChartEditorTimeScale.columnViewEnd(visualMs, songMs, opponent, column, downscroll, strumlineOffsetY)
        );
      }
    }
  }

  static function placeView(state:ChartEditorState,
    sprite:Null<flixel.FlxSprite>,
    edge:Null<flixel.FlxSprite>,
    left:Float,
    width:Float,
    songMs:Float,
    visualMs:Float,
    endMs:Float):Void
  {
    if (sprite == null || edge == null) return;
    sprite.visible = true;
    edge.visible = true;

    var startPixels:Float =
      (Math.abs(visualMs - songMs) > 0.5) ? ChartEditorTimeScale.msToPixels(visualMs) : state.scrollPositionInPixels
        + state.playheadPositionInPixels;
    var start:Float = state.gridToScreenY(startPixels);
    var cutoff:Float = state.gridToScreenY(ChartEditorTimeScale.msToPixels(Math.max(0, endMs)));
    var top:Float = Math.min(start, cutoff);
    sprite.setPosition(left, top);
    sprite.offset.set(0, 0);
    sprite.scale.set(width, Math.max(1, Math.abs(cutoff - start)));
    edge.visible = cutoff < FlxG.height && cutoff > 0;
    edge.setPosition(left, cutoff - 1);
    edge.offset.set(0, 0);
    edge.scale.set(width, 2);
  }

  public static function startAudioPlayback(state:ChartEditorState):Void
  {
    if (state.audioInstTrack == null && state.audioVocalTrackGroup.length == 0) return;

    // Don't allow the audio to be played while we're dragging any of the playheads
    if (state.playbarHeadDragging || state.gridPlayheadScrollAreaPressed || state.notePreviewPlayHeadDragging) return;
    state.stopWelcomeMusic();
    var startTime:Float = state.scrollPositionInMs + state.playheadPositionInMs - Conductor.instance.instrumentalOffset;
    if (state.audioInstTrack != null && startTime >= state.audioInstTrack.length - 1)
    {
      startTime = 0;
      state.audioInstTrack.time = 0;
      state.updateSongTime();
      state.moveScrollPositionToSong();
      state.noteDisplayDirty = true;
    }
    if (state.audioInstTrack != null) state.audioInstTrack.play(true, startTime);
    state.audioVocalTrackGroup.play(true, startTime);

    state.playbarPlay.text = '||'; // Pause
  }

  /**
   * Play the metronome tick sound.
   * @param high Whether to play the full beat sound rather than the quarter beat sound.
   */
  public static function playMetronomeTick(state:ChartEditorState, high:Bool = false):Void
  {
    state.playSound(Paths.sound('ui/editors/chart-editor/charting-sounds/metronome-${high ? '1' : '2'}').toString(), state.metronomeVolume);
  }

  /**
   * When setting the scroll position, except when automatically scrolling during song playback,
   * we need to update the conductor's current step time and the timestamp of the audio tracks.
   */
  public static function moveSongToScrollPosition(state:ChartEditorState):Void
  {
    // Update the songPosition in the audio tracks.
    if (state.audioInstTrack != null)
    {
      var wasPlaying:Bool = state.audioInstTrack.isPlaying;
      var seekTime:Float = state.scrollPositionInMs + state.playheadPositionInMs - Conductor.instance.instrumentalOffset;
      state.audioInstTrack.time = Math.min(seekTime, state.audioInstTrack.length);
      state.audioVocalTrackGroup.time = state.audioInstTrack.playbackTime;
      if (!wasPlaying)
      {
        // If the audio was paused, we need to pause the tracks again after moving them to the new position.
        state.audioInstTrack.pause();
        state.audioVocalTrackGroup.pause();
      }
      // Update the songPosition in the Conductor.
      state.updateSongTime();
    }

    // We need to update the note sprites because we changed the scroll position.
    state.noteDisplayDirty = true;
  }

  public static function moveScrollPositionToSong(state:ChartEditorState):Void
  {
    state.scrollPositionInPixels =
      ChartEditorTimeScale.stepToPixels(Conductor.instance.currentStepTime + Conductor.instance.instrumentalOffsetSteps)
      - state.playheadPositionInPixels;
    state.currentScrollEase = state.scrollPositionInPixels;
  }

  /**
   * Smoothly ease the song to a new scroll position over a duration.
   * @param targetScrollPosition The target position in the song, in pixels.
   */
  public static function easeSongToScrollPosition(state:ChartEditorState, targetScrollPosition:Float):Void
  {
    state.currentScrollEase = Math.max(-state.countdownLengthInPixels, targetScrollPosition);
    state.currentScrollEase = Math.min(state.currentScrollEase, state.songLengthInPixels);
    state.scrollPositionInPixels = MathUtil.snap(
      MathUtil.smoothLerpPrecision(state.scrollPositionInPixels, state.currentScrollEase, FlxG.elapsed, ChartEditorState.SCROLL_EASE_DURATION, 1 / 1000),
      state.currentScrollEase,
      1 / 1000
    );
    state.moveSongToScrollPosition();
  }

  /**
   * Smoothly ease the song to a new song time in milliseconds.
   * @param songTimeMs The target song time in milliseconds.
   */
  public static function easeToSongTimeMs(state:ChartEditorState, songTimeMs:Float):Void
  {
    if ((state.audioInstTrack != null && state.audioInstTrack.isPlaying) || state.audioVocalTrackGroup.playing)
    {
      state.stopAudioPlayback();
      state.scrollPositionInMs = songTimeMs;
      state.moveSongToScrollPosition();
      state.currentScrollEase = state.scrollPositionInPixels;
      state.startAudioPlayback();
      return;
    }
    state.easeSongToScrollPosition(ChartEditorTimeScale.msToPixels(songTimeMs));
  }

  /**
   * The song time shown while playing, moved forward every frame instead of only when the audio reports a new position.
   */
  static var smoothSongTime:Float = 0;

  /**
   * Updates the Conductor instance and checkes for time signature changes.
   */
  static var smoothSongTimeTicks:Float = -1;

  /**
   * Further apart than this, in milliseconds, the shown time jumps to the audio's time, like after seeking.
   */
  static final SMOOTH_SONG_TIME_SNAP_MS:Float = 100;

  /**
   * How much of the gap to the audio's time is closed each frame.
   */
  static final SMOOTH_SONG_TIME_CORRECTION:Float = 0.1;

  /**
   * The song time to show.
   */
  static function smoothedSongTime(state:ChartEditorState):Float
  {
    var audioTime:Float = state.audioInstTrack.playbackTime;
    if (!state.audioInstTrack.isPlaying)
    {
      smoothSongTime = audioTime;
      return audioTime;
    }

    if (FlxG.game.ticks == smoothSongTimeTicks) return smoothSongTime;
    smoothSongTimeTicks = FlxG.game.ticks;

    var predicted:Float = smoothSongTime + FlxG.elapsed * Constants.MS_PER_SEC * state.audioInstTrack.pitch;
    var gap:Float = audioTime - predicted;
    if (Math.abs(gap) > SMOOTH_SONG_TIME_SNAP_MS) smoothSongTime = audioTime;
    else
      smoothSongTime = Math.max(smoothSongTime, predicted + gap * SMOOTH_SONG_TIME_CORRECTION);
    return smoothSongTime;
  }

  public static function updateSongTime(state:ChartEditorState):Void
  {
    var oldTimeSignatureNum:Int = Conductor.instance.timeSignatureNumerator;
    var oldTimeSignatureDen:Int = Conductor.instance.timeSignatureDenominator;
    Conductor.instance.update(smoothedSongTime(state), false);
    if (Conductor.instance.timeSignatureNumerator != oldTimeSignatureNum || Conductor.instance.timeSignatureDenominator != oldTimeSignatureDen)
    {
      state.updateTimeSignature();
    }
  }

  /**
   * Rebuilds the grid lines and measure numbers after the time signature or a time change was modified.
   */
  public static function updateTimeSignature(state:ChartEditorState):Void
  {
    state.gridLinesDirty = true;
    state.measureTicks?.updateMeasureNumbers(true);
  }

  /**
   * Tick the metronome when playback crosses a beat (chart time).
   */
  static function handleMetronome(state:ChartEditorState, oldSongPosition:Float, newSongPosition:Float):Void
  {
    if (state.metronomeVolume <= 0.0 || state.metronomeMuted || state.isPlaytesting) return;
    if (newSongPosition <= oldSongPosition || newSongPosition < -state.countdownLengthInMs) return;
    var oldBeat:Int = Math.floor(Conductor.instance.getTimeInSteps(Math.max(-state.countdownLengthInMs, oldSongPosition)) / Constants.STEPS_PER_BEAT);
    var newBeat:Int = Math.floor(Conductor.instance.getTimeInSteps(newSongPosition) / Constants.STEPS_PER_BEAT);
    if (oldSongPosition >= -state.countdownLengthInMs && newBeat <= oldBeat) return;
    var measure:Float = Conductor.instance.getTimeInMeasures(Conductor.instance.getBeatTimeInMs(newBeat));
    state.playMetronomeTick(Math.abs(measure - Math.round(measure)) < 0.01);
  }

  static function handleCountdownSounds(state:ChartEditorState, oldSongPosition:Float, newSongPosition:Float):Void
  {
    if (state.isPlaytesting || newSongPosition <= oldSongPosition) return;
    var noteStyle:Null<funkin.play.notes.notestyle.NoteStyle> = NoteStyleRegistry.instance.fetchEntry(state.currentSongNoteStyle);
    if (noteStyle == null) return;
    var oldBeat:Int = Math.floor(Conductor.instance.getTimeInSteps(oldSongPosition) / Constants.STEPS_PER_BEAT);
    var newBeat:Int = Math.floor(Conductor.instance.getTimeInSteps(newSongPosition) / Constants.STEPS_PER_BEAT);
    if (newBeat <= oldBeat) return;

    var leadIn:Int = Math.round(Math.max(0, state.altInstrumentalPreviewOffsetBeats));
    var step:Null<funkin.play.Countdown.CountdownStep> = switch (newBeat + leadIn)
    {
      case -5:
        BEFORE;
      case -4:
        THREE;
      case -3:
        TWO;
      case -2:
        ONE;
      case -1:
        GO;
      case 0:
        AFTER;
      default:
        null;
    }
    if (step == null) return;

    var path = noteStyle.getCountdownSoundPath(step);
    if (path != null) funkin.audio.FunkinSound.playSoundOnce(path, {volume: Constants.COUNTDOWN_VOLUME});
  }

  public static function handleMusicPositionUpdate(state:ChartEditorState, oldSongPosition:Float, newSongPosition:Float):Void
  {
    handleMetronome(state, oldSongPosition, newSongPosition);
    handleCountdownSounds(state, oldSongPosition, newSongPosition);
    state._currentEvents = SongDataUtils.getEventsInTimeRange(state.currentSongChartEventData, oldSongPosition, newSongPosition);
    state._allowedEvents = SongDataUtils.getEventsWithKind(state._currentEvents, ChartEditorState._allowedEventsNames);

    // Assume notes are sorted by time.
    var notes:Array<SongNoteData> = state.currentSongChartNoteData;
    var low:Int = 0;
    var high:Int = notes.length;
    while (low < high)
    {
      var mid:Int = (low + high) >> 1;
      if (notes[mid].time < oldSongPosition) low = mid + 1;
      else
        high = mid;
    }
    for (noteIndex in low...notes.length)
    {
      var noteData:SongNoteData = notes[noteIndex];
      // Check for notes between the old and new song positions.

      if (noteData.time < oldSongPosition) // Note is in the past.
        continue;

      if (noteData.time > newSongPosition) break;

      /**
       * We hit a note.
       * We're gonna create scripted event and dispatch it all over the Chart Editor.
       */
      if (state._scriptNoteObj == null) state._scriptNoteObj = new NoteSprite(NoteStyleRegistry.instance.fetchDefault());
      state._scriptNoteObj.noteData = noteData;
      state._scriptNoteObj.kill();
      state._scriptNoteObj.direction = state._scriptNoteObj.noteData?.getDirection() ?? 0;
      state._scriptNoteObj.scrollFactor.set();

      var event = HitNoteScriptEvent.get(state._scriptNoteObj, 0.0, 0, (noteData.getStrumlineIndex() == 0 ? 'perfect' : 'sick'), false, 0);
      state.dispatchEvent(event, false);

      // Calling event.cancelEvent() skips all the other logic! Neat!
      if (event.eventCanceled)
      {
        state._scriptNoteObj = null;
        event.finish();

        continue;
      }

      // Hitsounds.
      if (state.hitsoundsEnabled)
      {
        switch (noteData.getStrumlineIndex())
        {
          case 0: // Player
            if (state.hitsoundVolumePlayer > 0) state.playSound(
              Paths.sound('ui/editors/chart-editor/charting-sounds/hitsound-player').toString(),
              state.hitsoundVolumePlayer,
              state.mixerGain(ChartEditorPlaybarMixer.HITSOUND_PLAYER)
            );
          case 1: // Opponent
            if (state.hitsoundVolumeOpponent > 0) state.playSound(
              Paths.sound('ui/editors/chart-editor/charting-sounds/hitsound-opponent').toString(),
              state.hitsoundVolumeOpponent,
              state.mixerGain(ChartEditorPlaybarMixer.HITSOUND_OPPONENT)
            );
        }
      }

      event.finish();
    }

    for (data in state._allowedEvents)
    {
      switch (data.eventKind)
      {
        case 'PlayAnimation':
          switch (data.getString('target').toLowerCase().trim())
          {
            case 'boyfriend' | 'bf' | 'player':
              state._eventTarget = state.currentPlayerCharacterPlayer;
            case 'dad' | 'opponent':
              state._eventTarget = state.currentOpponentCharacterPlayer;
          }
          if (state._eventTarget != null) state._eventTarget.playAnimManually(data.getString('anim') ?? 'idle', data.getBool('force') ?? false);

        case 'SetTargetBopSpeed':
          switch (data.getString('target').toLowerCase().trim())
          {
            case 'boyfriend' | 'bf' | 'player':
              state._eventTarget = state.currentPlayerCharacterPlayer;
            case 'dad' | 'opponent':
              state._eventTarget = state.currentOpponentCharacterPlayer;
          }
          if (state._eventTarget != null) state._eventTarget.setBopSpeed(data.getFloat('rate') ?? Constants.DEFAULT_PROP_RATE);
      }
    }

    state._currentEvents = null;
    state._allowedEvents.resize(0);
    state._eventTarget = null;
  }

  /**
   * Stop playback of the chart's instrumental and vocals.
   * @param welcomeMusic If `true`, queue the welcome music to play after a timeout. `false` to force the welcome music to stop too.
   */
  public static function stopAudioPlayback(state:ChartEditorState, welcomeMusic:Bool = true):Void
  {
    if (state.audioInstTrack == null && state.audioVocalTrackGroup.length == 0) return;

    if (state.audioInstTrack != null) state.audioInstTrack.pause();
    state.audioVocalTrackGroup.pause();

    if (welcomeMusic)
    {
      state.fadeInWelcomeMusic(ChartEditorState.WELCOME_MUSIC_FADE_IN_DELAY, ChartEditorState.WELCOME_MUSIC_FADE_IN_DURATION);
    }
    else
    {
      // Force the welcome music to stop too.
      state.stopWelcomeMusic();
    }

    state.playbarPlay.text = '>';
  }

  public static function toggleAudioPlayback(state:ChartEditorState):Void
  {
    if (state.audioInstTrack == null && state.audioVocalTrackGroup.length == 0) return;

    state.currentScrollEase = state.scrollPositionInPixels;

    if (state.audioInstTrack.isPlaying || state.audioVocalTrackGroup.playing)
    {
      // Pause
      state.stopAudioPlayback();
    }
    else
    {
      // Don't allow the audio to be played while we're dragging any of the playheads
      if (state.playbarHeadDragging || state.gridPlayheadScrollAreaPressed || state.notePreviewPlayHeadDragging) return;
      // Play
      state.startAudioPlayback();
    }
  }

  public static function scrollMouseToGrid(state:ChartEditorState, speed:Float = 0.5):Void
  {
    // Scroll the screen if the mouse is above or below the grid.
    if (FlxG.mouse.viewY < ChartEditorState.MENU_BAR_HEIGHT)
    {
      // Scroll up.
      var diff:Float = ChartEditorState.MENU_BAR_HEIGHT - FlxG.mouse.viewY;
      state.currentScrollEase -= diff * speed * ChartEditorTimeScale.VIEW_DIRECTION; // Too fast!
    }
    else if (FlxG.mouse.viewY > (state.playbarHeadLayout?.y ?? 0.0))
    {
      // Scroll down.
      var diff:Float = FlxG.mouse.viewY - (state.playbarHeadLayout?.y ?? 0.0);
      state.currentScrollEase += (diff * speed * ChartEditorTimeScale.VIEW_DIRECTION); // Too fast!
    }
  }
}
#end
