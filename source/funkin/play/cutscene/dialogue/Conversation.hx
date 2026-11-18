package funkin.play.cutscene.dialogue;

import flixel.group.FlxSpriteGroup;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxSort;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.data.IRegistryEntry;
import funkin.data.dialogue.ConversationData.DialogueEntryData;
import funkin.data.dialogue.ConversationData;
import funkin.data.dialogue.ConversationRegistry;
import funkin.data.dialogue.DialogueBoxRegistry;
import funkin.data.dialogue.SpeakerRegistry;
import funkin.graphics.FunkinSprite;
import funkin.group.FunkinGroup.FunkinSpriteGroup;
import funkin.group.FunkinGroup;
import funkin.modding.IScriptedClass.IDialogueScriptedClass;
import funkin.modding.IScriptedClass.ICutsceneScriptedClass;
import funkin.modding.IScriptedClass.IEventHandler;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.util.EaseUtil;
import funkin.util.SortUtil;

// Managing things with a single enum is a lot easier than a multitude of flags.

enum ConversationState
{
  /**
   * State hasn't been initialized yet.
   */
  Start;

  /**
   * A dialog is animating. If the dialog is static, this may only last for one frame.
   */
  Opening;

  /**
   * Text is scrolling and audio is playing. Speaker portrait is probably animating too.
   */
  Speaking;

  /**
   * Text is done scrolling and game is waiting for user to open another dialog.
   */
  Idle;

  /**
   * Fade out and leave conversation.
   */
  Ending;
}

/**
 * A high-level handler for dialogue.
 *
 * This shit is great for modders but it's pretty elaborate for how much it'll actually be used, lolol. -Eric
 */
@:nullSafety
class Conversation extends Cutscene implements IDialogueScriptedClass implements IEventHandler implements IRegistryEntry<ConversationData>
{
  /**
   * The current state of the conversation.
   */
  var state:ConversationState = ConversationState.Start;

  /**
   * The current entry in the dialogue.
   */
  var currentDialogueEntry:Int = 0;

  /**
   * Amount of current dialogue entries.
   */
  var currentDialogueEntryCount(get, never):Int;

  function get_currentDialogueEntryCount():Int
  {
    return _data?.dialogue?.length ?? 0;
  }

  /**
   * The current line in the current entry in the dialogue.
   */
  var currentDialogueLine:Int = 0;

  /**
   * Amount of current dialogue lines.
   */
  var currentDialogueLineCount(get, never):Int;

  function get_currentDialogueLineCount():Int
  {
    return currentDialogueEntryData?.text?.length ?? 0;
  }

  /**
   * The current dialogue entry.
   */
  var currentDialogueEntryData(get, never):Null<DialogueEntryData>;

  function get_currentDialogueEntryData():Null<DialogueEntryData>
  {
    if (_data == null || _data.dialogue == null) return null;
    if (currentDialogueEntry < 0 || currentDialogueEntry >= _data.dialogue.length) return null;

    return _data.dialogue[currentDialogueEntry];
  }

  /**
   * The actual current dialogue line.
   */
  var currentDialogueLineString(get, never):String;

  function get_currentDialogueLineString():String
  {
    // TODO: Replace "" with some placeholder text?
    return currentDialogueEntryData?.text[currentDialogueLine] ?? '';
  }

  /**
   * AUDIO
   */
  var music:Null<FunkinSound>;

  /**
   * GRAPHICS
   */
  var backdrop:Null<FunkinSprite>;

  var currentSpeaker:Null<Speaker>;
  var currentDialogueBox:Null<DialogueBox>;
  var pendingDialogueBoxPosition:Null<Array<Float>> = null;
  var pendingDialogueBoxPositionId:Null<String> = null;

  /**
   * Produce a list of all the AssetPaths that a conversation depends on to load.
   * This is used to ensure those assets are properly cached.
   *
   * @param type The type of AssetPath to return a list of paths for.
   * @param entryId The entry to query assets for.
   * @param params Additional parameters for retrieving the entry.
   * @return A list of AssetPaths of that type that the entry will use.
   */
  public static function queryAssets(type:AssetType, entryId:String, ?params:ConversationEntryParams):Array<AssetPath>
  {
    var results:Array<AssetPath> = [];

    var _data:Null<ConversationData> = Conversation._fetchData(entryId);
    if (_data == null) return [];

    for (dialogueEntry in _data.dialogue)
    {
      results.append(SpeakerRegistry.instance.queryAssets(type, dialogueEntry.speaker));
      results.append(DialogueBoxRegistry.instance.queryAssets(type, dialogueEntry.box));

      switch (type)
      {
        case SOUND:
          final typingSounds:Array<String> = getTypingSounds(dialogueEntry);
          for (soundPath in typingSounds)
          {
            if (soundPath != null && soundPath != '')
            {
              results.push(Paths.sound(soundPath));
            }
          }

        default:
          // No assets.
      }
    }

    switch (type)
    {
      case MUSIC:
        if (_data?.music?.asset != null && (_data.music?.asset?.length ?? 0) > 0)
        {
          results.push(Paths.music(_data?.music?.asset ?? "").audio());
        }

      case JSON:
        if (_data?.music?.asset != null && (_data.music?.asset?.length ?? 0) > 0)
        {
          results.push(Paths.music(_data?.music?.asset ?? "").metadata());
        }

      default:
        // No assets.
    }

    return results;
  }

  public function new(id:String, ?params:Dynamic)
  {
    super(id);

    this.id = id;
    this._data = _fetchData(id);

    if (_data == null)
    {
      throw 'Could not parse conversation data for id: $id';
    }
  }

  function setupMusic():Void
  {
    if (music != null) return;
    if (_data == null) return;

    if (_data.music == null || (_data.music.asset ?? '') == '') return;

    music = FunkinSound.loadSound(Paths.music(_data.music.asset).audio(), {
      volume: 0.0,
      looped: _data.music.looped ?? false,
      autoDestroy: true,
      autoPlay: true,
      stream: true
    });
    var fadeTime:Float = _data.music.fadeTime ?? 0.0;

    if (fadeTime > 0.0)
    {
      FlxTween.tween(music, {
        volume: 1.0
      }, fadeTime, {
        ease: FlxEase.linear
      });
    }
    else
    {
      if (music != null)
      {
        music.volume = 1.0;
      }
    }
  }

  public function pauseMusic():Void
  {
    if (music != null)
    {
      music.pause();
    }
  }

  public function resumeMusic():Void
  {
    if (music != null)
    {
      music.resume();
    }
  }

  function setupBackdrop():Void
  {
    if (_data == null) return;

    if (backdrop != null)
    {
      backdrop.destroy();
      remove(backdrop);
      backdrop = null;
    }

    backdrop = new FunkinSprite(0, 0);

    if (_data.backdrop == null) return;

    // Play intro
    switch (_data.backdrop)
    {
      case SOLID(backdropData):
        var targetColor:Null<FlxColor> = FlxColor.fromString(backdropData.color);
        backdrop.makeSolidColor(Std.int(FlxG.width), Std.int(FlxG.height), targetColor);
        var fadeTime = backdropData.fadeTime ?? 0.0;
        if (fadeTime > 0.0)
        {
          backdrop.alpha = 0.0;
          FlxTween.tween(backdrop, {
            alpha: 1.0
          }, fadeTime, {
            ease: EaseUtil.stepped(10)
          });
        }
        else
        {
          backdrop.alpha = 1.0;
        }
      default:
        return;
    }

    backdrop.zIndex = 10;
    add(backdrop);
    refresh();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    var event:UpdateScriptEvent = UpdateScriptEvent.get(elapsed);
    dispatchEvent(event);
  }

  function showCurrentSpeaker():Void
  {
    var nextSpeakerId:String = currentDialogueEntryData?.speaker ?? '';

    // Skip the next steps if the current speaker is already displayed.
    if ((currentSpeaker != null && currentSpeaker.alive) && nextSpeakerId == currentSpeaker.id) return;

    if (currentSpeaker != null)
    {
      remove(currentSpeaker);
      currentSpeaker.kill(); // Kill, don't destroy! We want to revive it later.
      currentSpeaker = null;
    }

    var nextSpeaker:Null<Speaker> = SpeakerRegistry.instance.fetchEntry(nextSpeakerId);

    if (nextSpeaker == null)
    {
      if (nextSpeakerId == null || nextSpeakerId == '')
      {
        trace('Dialogue entry has no speaker.');
      }
      else
      {
        trace('Speaker could not be retrieved.');
      }
      return;
    }

    if (!nextSpeaker.alive) nextSpeaker.revive();

    var event:ScriptEvent = ScriptEvent.get(CREATE);
    ScriptEventDispatcher.callEvent(nextSpeaker, event);
    event.finish();

    currentSpeaker = nextSpeaker;
    currentSpeaker.zIndex = 200;
    add(currentSpeaker);

    updateChildren();
    refresh();
  }

  function playSpeakerAnimation():Void
  {
    var nextSpeakerAnimation:Null<String> = currentDialogueEntryData?.speakerAnimation;

    if (nextSpeakerAnimation == null || nextSpeakerAnimation == '') return;

    if (currentSpeaker != null) currentSpeaker.playAnimation(nextSpeakerAnimation, true);
  }

  static final DEFAULT_TYPING_SOUND:Array<String> = ['gameplay/dialogue/boxes/roses/click'];

  static function getTypingSounds(entry:Null<DialogueEntryData>):Array<String>
  {
    if (entry == null || entry.sounds == null) return DEFAULT_TYPING_SOUND.copy(); // what
    return entry.sounds.copy();
  }

  function showCurrentDialogueBox():Void
  {
    var nextDialogueBoxId:String = currentDialogueEntryData?.box ?? '';

    // Skip the next steps if the current dialogue box is already displayed.
    if ((currentDialogueBox != null && currentDialogueBox.alive) && nextDialogueBoxId == currentDialogueBox.id)
    {
      currentDialogueBox.speed = currentDialogueEntryData?.speed ?? 1.0;
      return;
    }

    if (currentDialogueBox != null)
    {
      remove(currentDialogueBox);
      currentDialogueBox.kill(); // Kill, don't destroy! We want to revive it later.
      currentDialogueBox = null;
    }

    var nextDialogueBox:Null<DialogueBox> = DialogueBoxRegistry.instance.fetchEntry(nextDialogueBoxId);

    if (nextDialogueBox == null)
    {
      trace('Dialogue box could not be retrieved.');
      return;
    }
    if (!nextDialogueBox.alive) nextDialogueBox.revive();

    var event:ScriptEvent = ScriptEvent.get(CREATE);
    ScriptEventDispatcher.callEvent(nextDialogueBox, event);
    event.finish();

    currentDialogueBox = nextDialogueBox;
    currentDialogueBox.zIndex = 300;

    if (pendingDialogueBoxPosition != null && pendingDialogueBoxPositionId == nextDialogueBoxId)
    {
      nextDialogueBox.restorePosition(pendingDialogueBoxPosition);
      pendingDialogueBoxPosition = null;
      pendingDialogueBoxPositionId = null;
    }

    currentDialogueBox.typingCompleteCallback = this.onTypingComplete;
    currentDialogueBox.speed = currentDialogueEntryData?.speed ?? 1.0;

    add(currentDialogueBox);
    refresh();
  }

  function playDialogueBoxAnimation():Void
  {
    var nextDialogueBoxAnimation:Null<String> = currentDialogueEntryData?.boxAnimation;

    if (nextDialogueBoxAnimation == null || nextDialogueBoxAnimation == '') return;

    if (currentDialogueBox != null) currentDialogueBox.playAnimation(nextDialogueBoxAnimation, true);
  }

  function onTypingComplete():Void
  {
    if (this.state == ConversationState.Speaking)
    {
      this.state = ConversationState.Idle;

      final autoAdvance:Bool = currentDialogueEntryData?.autoAdvance ?? false;
      final autoAdvanceFromLine:Int = currentDialogueEntryData?.autoAdvanceFromLine ?? 0;

      if (autoAdvance && currentDialogueLine >= autoAdvanceFromLine)
      {
        advanceConversation();
      }
    }
    else
    {
      trace(' WARNING '.bg_yellow().bold() + ' Unexpected state transition from ${this.state}');
      this.state = ConversationState.Idle;
    }
  }

  /**
   * Dispatch an event to attempt to advance the conversation.
   * This is done once at the start of the conversation, and once whenever the user presses CONFIRM to advance the conversation.
   *
   * The broadcast event may be cancelled by modules or ScriptedConversations. This will prevent the conversation from actually advancing.
   * This is useful if you want to manually play an animation or something.
   */
  public function advanceConversation():Void
  {
    var event:Null<DialogueScriptEvent> = null;

    switch (state)
    {
      case ConversationState.Start:
        startCutscene();
        return;
      case ConversationState.Opening | ConversationState.Speaking:
        event = DialogueScriptEvent.get(DIALOGUE_COMPLETE_LINE, this, true);
      case ConversationState.Idle:
        event = DialogueScriptEvent.get(DIALOGUE_LINE, this, true);
      case ConversationState.Ending:
        // Skip the outro.
        endOutro();
        return;
      default:
        // Do nothing.
    }

    if (event != null)
    {
      dispatchEvent(event);
    }
  }

  /**
   * Reset the conversation back to the start.
   */
  public function resetConversation():Void
  {
    pendingDialogueBoxPosition = null;
    pendingDialogueBoxPositionId = null;

    // Reset the progress in the dialogue.
    currentDialogueEntry = 0;
    currentDialogueLine = 0;
    this.state = ConversationState.Start;

    if (outroTween != null)
    {
      outroTween.cancel();
    }
    outroTween = null;

    if (this.music != null)
    {
      this.music.stop();
      this.music = null;
    }

    if (currentSpeaker != null)
    {
      currentSpeaker.kill();
      remove(currentSpeaker);
      currentSpeaker = null;
    }

    if (currentDialogueBox != null)
    {
      pendingDialogueBoxPosition = currentDialogueBox.capturePosition();
      pendingDialogueBoxPositionId = currentDialogueBox.id;

      currentDialogueBox.kill();
      remove(currentDialogueBox);
      currentDialogueBox = null;
    }

    if (backdrop != null)
    {
      backdrop.destroy();
      remove(backdrop);
      backdrop = null;
    }

    startConversation();
  }

  /**
   * Dispatch an event to attempt to immediately end the conversation.
   *
   * The broadcast event may be cancelled by modules or ScriptedConversations. This will prevent the conversation from being cancelled.
   * This is useful if you want to prevent an animation from being skipped or something.
   */
  public function skipConversation():Void
  {
    var event:DialogueScriptEvent = DialogueScriptEvent.get(DIALOGUE_SKIP, this, true);
    dispatchEvent(event);
  }

  var outroTween:Null<FlxTween> = null;

  public function startOutro():Void
  {
    switch (_data?.outro)
    {
      case FADE(outroData):
        outroTween = FlxTween.tween(this, {
          alpha: 0.0
        }, outroData.fadeTime, {
          type: ONESHOT, // holy shit like the game no way
          startDelay: 0,
          onComplete: (_) -> endOutro(),
          ease: EaseUtil.stepped(8)
        });

        if (this.music != null) FlxTween.tween(this.music, {
          volume: 0.0
        }, outroData.fadeTime);
      case NONE(_):
        // Immediately clean up.
        endOutro();
      default:
        // Immediately clean up.
        endOutro();
    }
  }

  public var completeCallback:Null<Void->Void> = null;

  public function endOutro():Void
  {
    var event:ScriptEvent = ScriptEvent.get(DESTROY);
    ScriptEventDispatcher.callEvent(this, event);
    event.finish();
  }

  /**
   * Performed as the conversation starts.
   */
  override public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    // Fade in the music and backdrop.
    setupMusic();
    setupBackdrop();

    // Advance the conversation.
    state = ConversationState.Opening;

    showCurrentDialogueBox();
    playDialogueBoxAnimation();
  }

  /**
   * Display the next line of conversation.
   */
  public function onDialogueLine(event:DialogueScriptEvent):Void
  {
    propagateEvent(event);
    if (event.eventCanceled) return;

    // Perform the actual logic to advance the conversation.
    currentDialogueLine += 1;
    if (currentDialogueLine >= currentDialogueLineCount)
    {
      // Open the next entry.
      currentDialogueLine = 0;
      currentDialogueEntry += 1;

      if (currentDialogueEntry >= currentDialogueEntryCount)
      {
        endCutscene();
      }
      else
      {
        if (state == Idle)
        {
          showCurrentDialogueBox();
          playDialogueBoxAnimation();

          state = Opening;
        }
      }
    }
    else
    {
      // Continue the dialog with more lines.
      state = Speaking;
      if (currentDialogueBox != null) currentDialogueBox.appendText(currentDialogueLineString, getTypingSounds(currentDialogueEntryData));
    }
  }

  /**
   * Skip the scrolling of the next line of conversation.
   */
  public function onDialogueCompleteLine(event:DialogueScriptEvent):Void
  {
    propagateEvent(event);
    if (event.eventCanceled) return;

    if (currentDialogueBox != null) currentDialogueBox.skip();
  }

  /**
   * Skip to the end of the conversation, immediately triggering the DIALOGUE_END event.
   */
  override public function onCutsceneSkip(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);
    if (event.eventCanceled) return;

    endCutscene();
  }

  override public function onCutsceneEnd(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    state = Ending;
  }

  override public function onCreate(event:ScriptEvent):Void
  {
    super.onCreate(event);

    // Reset the progress in the dialogue.
    currentDialogueEntry = 0;
    currentDialogueLine = 0;
    this.state = ConversationState.Start;

    // Prevents incorrect speaker behavior.
    showCurrentSpeaker();
  }

  // Only used for events/scripts.

  override public function onUpdate(event:UpdateScriptEvent):Void
  {
    super.onUpdate(event);

    propagateEvent(event);

    if (event.eventCanceled) return;

    switch (state)
    {
      case ConversationState.Start:
        // Wait for advance() to be called and DIALOGUE_LINE to be dispatched.
        return;
      case ConversationState.Opening:
        // Backdrop animation should have started.
        // Box animations should have started.
        final expectedBoxAnimation:Null<String> = currentDialogueEntryData?.boxAnimation;
        final hasBlockingBoxAnimation:Bool =
          currentDialogueBox != null
          && expectedBoxAnimation != null
          && expectedBoxAnimation != ''
          && currentDialogueBox.getCurrentAnimation() == expectedBoxAnimation
          && !currentDialogueBox.isCurrentAnimationLooped()
          && !currentDialogueBox.isAnimationFinished();

        if (currentDialogueBox != null && !hasBlockingBoxAnimation)
        {
          // Box animations have finished.

          // Start playing the speaker animation.
          state = ConversationState.Speaking;
          showCurrentSpeaker();
          playSpeakerAnimation();
          currentDialogueBox.setText(currentDialogueLineString, getTypingSounds(currentDialogueEntryData));
        }
        return;
      case ConversationState.Speaking:
        // Speaker animation should be playing.
        return;
      case ConversationState.Idle:
        // Waiting for user input via `advanceConversation()`.
        return;
      case ConversationState.Ending:
        if (outroTween == null) startOutro();
        return;
    }
  }

  override public function onDestroy(event:ScriptEvent):Void
  {
    super.onDestroy(event);

    propagateEvent(event);

    if (outroTween != null)
    {
      outroTween.cancel();
    }
    outroTween = null;

    if (this.music != null) this.music.stop();
    this.music = null;

    if (currentSpeaker != null)
    {
      currentSpeaker.kill();
      remove(currentSpeaker);
      currentSpeaker = null;
    }

    if (currentDialogueBox != null)
    {
      currentDialogueBox.kill();
      remove(currentDialogueBox);
      currentDialogueBox = null;
    }

    if (backdrop != null)
    {
      backdrop.destroy();
      remove(backdrop);
      backdrop = null;
    }

    this.clear();

    if (completeCallback != null) completeCallback();
  }

  override public function onScriptEvent(event:ScriptEvent):Void
  {
    super.onScriptEvent(event);

    propagateEvent(event);
  }

  /**
   * As this event is dispatched to the Conversation, it is also dispatched to the active speaker.
   * @param event
   */
  function propagateEvent(event:ScriptEvent):Void
  {
    if (this.currentDialogueBox != null && this.currentDialogueBox.exists)
    {
      ScriptEventDispatcher.callEvent(this.currentDialogueBox, event);
    }
    if (this.currentSpeaker != null && this.currentSpeaker.exists)
    {
      ScriptEventDispatcher.callEvent(this.currentSpeaker, event);
    }
  }

  /**
   * Calls `kill()` on the group's members and then on the group itself.
   * You can revive this group later via `revive()` after this.
   */
  override public function revive():Void
  {
    super.revive();
    this.alpha = 1;
    this.visible = true;
  }

  /**
   * Calls `kill()` on the group's members and then on the group itself.
   * You can revive this group later via `revive()` after this.
   */
  override public function kill():Void
  {
    alive = false;
    exists = false;

    if (outroTween != null)
    {
      outroTween.cancel();
      outroTween = null;
    }

    super.kill();
  }

  override public function toString():String
  {
    return 'Conversation($id)';
  }
}
