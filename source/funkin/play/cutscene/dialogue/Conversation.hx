package funkin.play.cutscene.dialogue;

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
import funkin.play.cutscene.type.CutsceneType;

/**
 * Represents current state of the conversation.
 */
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
   * Must end the conversation.
   */
  Ending;

  /**
   * Fade out and leave conversation.
   */
  Outro;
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
   * CONSTANTS
   */
  public static final DEFAULT_TYPING_SOUND:Array<String> = ['gameplay/dialogue/boxes/roses/click'];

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
  /**
   * The music playing in the dialogue.
   */
  var music:Null<FunkinSound>;

  /**
   * GRAPHICS
   */
  /**
   * A backdrop behind the dialogue.
   */
  var backdrop:Null<FunkinSprite>;

  /**
   * Current speaker sprite.
   */
  var currentSpeaker:Null<Speaker>;

  /**
   * Current dialogue box sprite.
   */
  var currentDialogueBox:Null<DialogueBox>;

  /**
   * A position the dialogue box should restore its position to.
   */
  var pendingDialogueBoxPosition:Null<Array<Float>> = null;

  /**
   * ID of the dialogue box which position was saved.
   */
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

  /**
   * Whether the dialogue text is typing.
   */
  public function isTyping():Bool
  {
    if (currentDialogueBox == null || currentDialogueBox.textDisplay == null) return false;

    return currentDialogueBox.textDisplay.typing;
  }

  /**
   * Gets a list of typing sounds.
   */
  public static function getTypingSounds(entry:Null<DialogueEntryData>):Array<String>
  {
    if (entry == null || entry.sounds == null) return DEFAULT_TYPING_SOUND.copy(); // what
    return entry.sounds.copy();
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

    onCutsceneNextKey = advanceConversation;
    destroyOnEnd = false;
  }

  override function resetForReuse():Void
  {
    resetConversation();
    pendingDialogueBoxPosition = null;
    pendingDialogueBoxPositionId = null;
    alpha = 1.0;
  }

  /**
   * Setup the music of the dialogue.
   */
  function setupMusic():Void
  {
    if (music != null || _data == null || _data?.music == null || (_data?.music?.asset ?? '') == '') return;

    final audioAsset:String = _data?.music?.asset ?? '';
    final audioPath:AssetPath = Paths.music(audioAsset).audio();

    music = FunkinSound.loadSound(audioPath, {
      volume: 0.0,
      looped: _data?.music?.looped ?? false,
      autoDestroy: true,
      autoPlay: true,
      stream: true
    });

    if (music == null) return;

    final fadeTime:Float = _data.music?.fadeTime ?? 0.0;
    if (fadeTime > 0.0)
    {
      FlxTween.tween(music, {
        volume: _data?.music?.volume ?? 1
      }, fadeTime, {
        ease: FlxEase.linear
      });

      return;
    }

    music.volume = 1.0;
  }

  /**
   * Pauses dialogue music.
   */
  public function pauseMusic():Void
  {
    music?.pause();
  }

  /**
   * Resumes dialogue music.
   */
  public function resumeMusic():Void
  {
    music?.resume();
  }

  /**
   * Setup the backdrop of the conversation.
   */
  function setupBackdrop():Void
  {
    if (_data == null) return;

    if (backdrop != null)
    {
      remove(backdrop);
      backdrop.destroy();
      backdrop = null;
    }

    backdrop = new FunkinSprite(0, 0);

    if (_data.backdrop == null) return;

    // Play intro
    switch (_data.backdrop)
    {
      case SOLID(backdropData):
        final targetColor:Null<FlxColor> = FlxColor.fromString(backdropData.color);
        backdrop.makeSolidColor(Std.int(FlxG.width), Std.int(FlxG.height), targetColor);

        final fadeTime = backdropData.fadeTime ?? 0.0;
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

  /**
   * Switches the speaker sprite to the current one.
   */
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
        trace('[CUTSCENE] Dialogue entry has no speaker.');
      }
      else
      {
        trace('[CUTSCENE] Speaker could not be retrieved.');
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

  /**
   * Play current speaker's animation.
   */
  function playSpeakerAnimation():Void
  {
    var nextSpeakerAnimation:Null<String> = currentDialogueEntryData?.speakerAnimation;

    if (nextSpeakerAnimation == null || nextSpeakerAnimation == '') return;

    currentSpeaker?.playAnimation(nextSpeakerAnimation, true);
  }

  /**
   * Switches the dialogue box to the current one.
   */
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
      trace('[CUTSCENE] Dialogue box could not be retrieved.');
      return;
    }
    if (!nextDialogueBox.alive) nextDialogueBox.revive();

    var event:ScriptEvent = ScriptEvent.get(CREATE);
    ScriptEventDispatcher.callEvent(nextDialogueBox, event);
    event.finish();

    currentDialogueBox = nextDialogueBox;
    currentDialogueBox.zIndex = 300;
    currentDialogueBox.speed = currentDialogueEntryData?.speed ?? 1.0;
    currentDialogueBox.typingCallback = typeConversation;
    currentDialogueBox.completeCallback = completeConversationTyping;

    if (pendingDialogueBoxPosition != null && pendingDialogueBoxPositionId == nextDialogueBoxId)
    {
      nextDialogueBox.restorePosition(pendingDialogueBoxPosition);
      pendingDialogueBoxPosition = null;
      pendingDialogueBoxPositionId = null;
    }

    add(currentDialogueBox);
    refresh();
  }

  /**
   * Plays the current dialogue box's animation
   */
  function playDialogueBoxAnimation():Void
  {
    var nextDialogueBoxAnimation:Null<String> = currentDialogueEntryData?.boxAnimation;

    if (nextDialogueBoxAnimation == null || nextDialogueBoxAnimation == '') return;

    if (currentDialogueBox != null) currentDialogueBox.playAnimation(nextDialogueBoxAnimation, true);
  }

  /**
   * Completes conversation typing.
   */
  public function completeConversationTyping():Void
  {
    var event:DialogueScriptEvent = DialogueScriptEvent.get(DIALOGUE_TYPING_COMPLETE, this, isTyping(), true);
    dispatchEvent(event);
  }

  /**
   * Dispatches typing event.
   */
  public function typeConversation():Void
  {
    var event:DialogueScriptEvent = DialogueScriptEvent.get(DIALOGUE_TYPING, this, isTyping(), true);
    dispatchEvent(event);
  }

  /**
   * Completes the dialogue line.
   */
  public function completeConversationLine():Void
  {
    var event:DialogueScriptEvent = DialogueScriptEvent.get(DIALOGUE_COMPLETE_LINE, this, isTyping(), true);
    dispatchEvent(event);
  }

  /**
   * Starts the dialogue line.
   */
  public function startConversationLine():Void
  {
    var event:DialogueScriptEvent = DialogueScriptEvent.get(DIALOGUE_LINE, this, isTyping(), true);
    dispatchEvent(event);
  }

  /**
   * Reset the conversation back to the start.
   */
  public function resetConversation():Void
  {
    this.alpha = 1.0;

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
  }

  // lol..

  override public function prepareRestart():Void
  {
    resetConversation();
  }

  override public function endCutscene()
  {
    super.endCutscene();
    state = Ending;
  }

  public function endConversation()
  {
    trace('[CUTSCENE] Ending conversation');
    state = Ending;
  }

  var outroTween:Null<FlxTween> = null;

  public function startOutro():Void
  {
    state = Outro;

    if (outroTween != null)
    {
      outroTween.cancel();
      outroTween = null;
    }

    switch (_data?.outro)
    {
      case FADE(outroData):
        outroTween = FlxTween.tween(this, {
          alpha: 0.0
        }, outroData.fadeTime, {
          type: ONESHOT, // holy shit like the game no way
          startDelay: 0,
          onComplete: (_) -> endCutscene(),
          ease: EaseUtil.stepped(8)
        });

        if (this.music != null) FlxTween.tween(this.music, {
          volume: 0.0
        }, outroData.fadeTime);
      default:
        // Immediately end the cutscene.
        endCutscene();
    }
  }

  /**
   * Performed as the conversation starts.
   */
  override public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
    super.onCutsceneStart(event);

    if (!playing || event.eventCanceled) return;

    // Initialize music and backdrop
    setupMusic();
    setupBackdrop();

    // Advance the conversation.
    state = ConversationState.Opening;

    showCurrentDialogueBox();
    playDialogueBoxAnimation();
  }

  /**
   * Attempt to advance the conversation.
   */
  public function advanceConversation():Void
  {
    switch (state)
    {
      case ConversationState.Start:
        startCutscene();
        return;
      case ConversationState.Opening | ConversationState.Speaking:
        completeConversationLine();
        return;
      case ConversationState.Idle:
        startConversationLine();
        return;
      case ConversationState.Ending:
        // Skip the outro.
        endConversation();
        return;
      default:
        // Do nothing.
    }
  }

  /**
   * Performed as the conversation restarts.
   */
  override function onCutscenePause(event:CutsceneScriptEvent):Void
  {
    super.onCutscenePause(event);

    if (event.eventCanceled) return;

    if (outroTween != null)
    {
      outroTween.active = false;
    }

    pauseMusic();
  }

  override function onCutsceneResume(event:CutsceneScriptEvent):Void
  {
    super.onCutsceneResume(event);

    if (event.eventCanceled) return;

    if (outroTween != null)
    {
      outroTween.active = true;
    }

    resumeMusic();
  }

  /**
   * Performed as the dialogue text completes typing.
   */
  public function onDialogueTypingComplete(event:DialogueScriptEvent):Void
  {
    propagateEvent(event);

    if (this.state == ConversationState.Speaking)
    {
      this.state = ConversationState.Idle;

      final autoAdvance:Bool = currentDialogueEntryData?.autoAdvance ?? false;
      final autoAdvanceFromLine:Int = currentDialogueEntryData?.autoAdvanceFromLine ?? 0;

      if (autoAdvance && currentDialogueLine >= autoAdvanceFromLine)
      {
        cutsceneNext();
      }
    }
    else
    {
      trace(' WARNING '.bg_yellow().bold() + ' [CUTSCENE] Unexpected state transition from ${this.state}');
      this.state = ConversationState.Idle;
    }
  }

  /**
   * Performed as the dialogue text is typing.
   */
  public function onDialogueTyping(event:DialogueScriptEvent):Void
  {
    propagateEvent(event);
  }

  /**
   * Display the next line of conversation.
   */
  public function onDialogueLine(event:DialogueScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    // Perform the actual logic to advance the conversation.
    currentDialogueLine++;
    if (currentDialogueLine >= currentDialogueLineCount)
    {
      // Open the next entry.
      currentDialogueLine = 0;
      currentDialogueEntry++;

      if (currentDialogueEntry >= currentDialogueEntryCount)
      {
        endConversation();

        return;
      }

      if (state == Idle)
      {
        state = ConversationState.Opening;

        showCurrentDialogueBox();
        playDialogueBoxAnimation();
      }
    }
    else
    {
      // Continue the dialog with more lines.
      state = Speaking;

      if (currentDialogueBox != null)
      {
        currentDialogueBox.appendText(currentDialogueLineString, getTypingSounds(currentDialogueEntryData), currentDialogueEntryData?.typingVolume ?? 0.6);
      }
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

  override public function onCreate(event:ScriptEvent):Void
  {
    // Reset the progress in the dialogue.
    currentDialogueEntry = 0;
    currentDialogueLine = 0;
    this.state = ConversationState.Start;
  }

  // Only used for events/scripts.

  override public function onUpdate(event:UpdateScriptEvent):Void
  {
    super.onUpdate(event);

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
          currentDialogueBox.setText(currentDialogueLineString, getTypingSounds(currentDialogueEntryData), currentDialogueEntryData?.typingVolume ?? 0.6);
        }
        return;
      case ConversationState.Speaking:
        // Speaker animation should be playing.
        return;
      case ConversationState.Idle:
        // Waiting for user input via `cutsceneNext()`.
        return;
      case ConversationState.Ending:
        startOutro();
        return;
      case ConversationState.Outro:
        // Wait for the outro to finish.
        return;
    }
  }

  override public function onDestroy(event:ScriptEvent):Void
  {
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

    super.onDestroy(event);

    this.clear();
  }

  override public function toString():String
  {
    return 'Conversation($id)';
  }

  override public function getType():CutsceneType
  {
    return CutsceneType.CONVERSATION;
  }
}
