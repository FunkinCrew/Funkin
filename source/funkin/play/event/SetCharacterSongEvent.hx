package funkin.play.event;

import flixel.FlxObject;
import flixel.math.FlxPoint;
import funkin.data.character.CharacterRegistry;
import funkin.data.event.SongEventSchema;
import funkin.data.event.SongEventSchema.SongEventFieldType;
import funkin.data.freeplay.player.PlayerRegistry;
import funkin.data.song.SongData.SongChartData;
import funkin.data.song.SongData.SongEventData;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.stage.Stage;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AssetPath;

/**
 * Swaps character mid-song.
 *
 * Example: change the opponent to "pico":
 * ```
 * {
 *   "e": "SetCharacter",
 *   "v": {
 *     "char": 1,
 *     "id": "pico",
 *
 *     // Optional params:
 *     "continueSing": true,
 *     "moveCamera": true,
 *     "copyOffset": false
 *   }
 * }
 * ```
 */
class SetCharacterSongEvent extends SongEvent
{
  public static final EVENT_ID:String = 'SetCharacter';
  public static final DEFAULT_CHAR:Int = 1; // a.k.a. Opponent
  public static final DEFAULT_ID:String = Constants.DEFAULT_CHARACTER;
  public static final DEFAULT_CONTINUE_SING:Bool = true;
  public static final DEFAULT_MOVE_CAMERA:Bool = true;
  public static final DEFAULT_COPY_OFFSET:Bool = false;

  /**
   * How close the camera has to be to the old character to follow the new one.
   */
  static final CAMERA_FOCUS_EPSILON:Float = 2.0;

  static final SLOTS:Array<CharacterType> = [BF, DAD, GF];

  var stage:Null<Stage> = null;

  /**
   * Every character created for the stage, keyed by `slot:characterId`.
   */
  var pool:Map<String, BaseCharacter> = [];

  /**
   * The characters the stage started with, keyed by slot. An empty string means the slot was empty.
   */
  var originalIds:Map<String, String> = [];

  /**
   * The camera follow point of an editor. In gameplay the PlayState one is used.
   */
  var editorCameraFollow:Null<FlxObject> = null;

  var editorSetupCharacter:Null<BaseCharacter->Void> = null;

  public function new()
  {
    super(EVENT_ID, {
      processOldEvents: true
    });
  }

  override public function queryAssets(type:AssetType, data:SongEventData):Array<AssetPath>
  {
    var results:Array<AssetPath> = super.queryAssets(type, data);

    var characterId:Null<String> = getCharacterId(data);
    if (characterId == null || !CharacterRegistry.instance.hasEntry(characterId)) return results;

    results.appendUnique(CharacterRegistry.instance.queryAssets(type, characterId));

    if (resolveSlot(data.value?.char) == BF)
    {
      var ownerId:Null<String> = PlayerRegistry.instance.getCharacterOwnerId(characterId);
      if (ownerId != null) results.appendUnique(GameOverSubState.queryAssets(type, ownerId));
    }

    return results.filterNull();
  }

  override public function onSongLoaded(event:SongLoadScriptEvent):Void
  {
    if (usePlayStateStage()) preload(collectChanges(event.events ?? []));
  }

  override public function handleEvent(data:SongEventData):Void
  {
    if (!usePlayStateStage()) return;

    var change:Null<CharacterChange> = parseChange(data);
    if (change == null)
    {
      trace(' WARNING '.warning() + ' SetCharacterSongEvent: Invalid event data ' + data.value);
      return;
    }

    swapCharacter(change.slot, change.characterId, getOptions(data));
  }

  override public function onSongRetry(event:SongRetryEvent):Void
  {
    if (isPlayStateStage()) restoreOriginals();
  }

  override public function onDestroy(event:ScriptEvent):Void
  {
    if (isPlayStateStage()) detachStage();
  }

  /**
   * Starts managing the characters of the given stage, and drops the pool of the previous one.
   * @param cameraFollow Editors only: the camera follow point to move to the new character.
   * @param setupCharacter Editors only: called once for each new character before it goes on the stage.
   */
  public function attachStage(newStage:Stage,
    ?cameraFollow:FlxObject,
    ?setupCharacter:BaseCharacter->Void):Void
  {
    detachStage();

    stage = newStage;
    editorCameraFollow = cameraFollow;
    editorSetupCharacter = setupCharacter;

    for (slot in SLOTS)
    {
      var character:Null<BaseCharacter> = stage.getCharacter(getSlotKey(slot));
      originalIds.set(getSlotKey(slot), character?.characterId ?? '');
      if (character != null) pool.set(getPoolKey(slot, character.characterId), character);
    }
  }

  public function detachStage():Void
  {
    if (stage != null)
    {
      for (character in pool)
      {
        if (isOnStage(character)) continue;

        var event:ScriptEvent = ScriptEvent.get(DESTROY, false);
        ScriptEventDispatcher.callEvent(character, event);
        event.finish();
        character.kill();
        character.destroy();
      }
    }

    pool.clear();
    originalIds.clear();
    stage = null;
    editorCameraFollow = null;
    editorSetupCharacter = null;
  }

  public function preload(changes:Array<CharacterChange>):Void
  {
    if (stage == null) return;

    for (change in changes)
    {
      if (getOrCreateCharacter(change.slot, change.characterId) == null)
      {
        trace(' WARNING '.warning() + ' SetCharacterSongEvent: Could not preload character "${change.characterId}".');
      }
    }
  }

  /**
   * Puts back the characters the stage started with.
   */
  public function restoreOriginals():Void
  {
    if (stage == null) return;

    var silent:SetCharacterOptions = {
      continueSing: false,
      moveCamera: false,
      copyOffset: false
    };

    for (slot in SLOTS)
    {
      var originalId:String = originalIds.get(getSlotKey(slot)) ?? '';
      var current:Null<BaseCharacter> = stage.getCharacter(getSlotKey(slot));

      if (originalId != '') swapCharacter(slot, originalId, silent);
      else if (current != null) removeFromStage(slot, current);
    }
  }

  /**
   * Replaces the character in the given slot.
   * @return `true` if the character was swapped.
   */
  public function swapCharacter(slot:CharacterType, characterId:String, ?options:SetCharacterOptions):Bool
  {
    if (stage == null) usePlayStateStage();
    if (stage == null) return false;

    var slotKey:String = getSlotKey(slot);
    var oldCharacter:Null<BaseCharacter> = stage.getCharacter(slotKey);
    if (oldCharacter?.characterId == characterId) return false;

    if (oldCharacter == null && originalIds.get(slotKey) != '') return false;

    var newCharacter:Null<BaseCharacter> = getOrCreateCharacter(slot, characterId);
    if (newCharacter == null)
    {
      trace(' WARNING '.warning() + ' SetCharacterSongEvent: Could not create character "${characterId}", keeping the current one.');
      return false;
    }

    if (oldCharacter == null)
    {
      addToStage(slot, newCharacter);
      return true;
    }

    var singAnim:Null<String> = oldCharacter.isSinging() ? oldCharacter.getCurrentAnimation() : null;
    var holdTimer:Float = oldCharacter.holdTimer;
    var oldFocus:FlxPoint = FlxPoint.get(oldCharacter.cameraFocusPoint.x, oldCharacter.cameraFocusPoint.y);
    var offsetX:Float = oldCharacter.x - oldCharacter.originalPosition.x;
    var offsetY:Float = oldCharacter.y - oldCharacter.originalPosition.y;

    removeFromStage(slot, oldCharacter);
    addToStage(slot, newCharacter);

    if (options?.copyOffset ?? DEFAULT_COPY_OFFSET)
    {
      newCharacter.x = newCharacter.originalPosition.x + offsetX;
      newCharacter.y = newCharacter.originalPosition.y + offsetY;
    }

    if ((options?.continueSing ?? DEFAULT_CONTINUE_SING) && singAnim != null)
    {
      playSingAnimation(newCharacter, singAnim, holdTimer);
    }

    if (options?.moveCamera ?? DEFAULT_MOVE_CAMERA) refocusCamera(oldFocus, newCharacter);
    oldFocus.put();

    return true;
  }

  /**
   * Shaders, alpha and visibility are applied by the stage and its scripts in `addCharacter()`.
   */
  function addToStage(slot:CharacterType, character:BaseCharacter):Void
  {
    stage.addCharacter(character, slot);
    stage.refresh();

    // The stage only sends ADDED during gameplay.
    if (PlayState.instance == null)
    {
      var event:ScriptEvent = ScriptEvent.get(ADDED);
      ScriptEventDispatcher.callEvent(character, event);
      event.finish();
    }

    #if FEATURE_DEBUG_FUNCTIONS
    FlxG.console.registerObject(getSlotKey(slot), character);
    #end
  }

  function removeFromStage(slot:CharacterType, character:BaseCharacter):Void
  {
    switch (slot)
    {
      case BF:
        stage.getBoyfriend(true);
      case DAD:
        stage.getDad(true);
      case GF:
        stage.getGirlfriend(true);
      default:
    }

    character.holdTimer = 0;
    character.tempVocals = false;
    character.canPlayOtherAnims = true;
  }

  static function playSingAnimation(character:BaseCharacter, anim:String, holdTimer:Float):Void
  {
    if (!character.hasAnimation(anim) && anim.endsWith(Constants.ANIMATION_HOLD_SUFFIX))
    {
      anim = anim.substring(0, anim.length - Constants.ANIMATION_HOLD_SUFFIX.length);
    }
    if (!character.hasAnimation(anim)) return;

    character.playAnimation(anim, true);
    character.holdTimer = holdTimer;
  }

  function getOrCreateCharacter(slot:CharacterType, characterId:String):Null<BaseCharacter>
  {
    var key:String = getPoolKey(slot, characterId);
    var pooled:Null<BaseCharacter> = pool.get(key);
    if (pooled != null && pooled.exists) return pooled;

    if (!CharacterRegistry.instance.hasEntry(characterId)) return null;

    var character:Null<BaseCharacter> = null;
    try
    {
      character = CharacterRegistry.instance.fetchEntry(characterId);
      if (character != null)
      {
        character.currentStage = stage;
        if (editorSetupCharacter != null) editorSetupCharacter(character);
      }
    }
    catch (e)
    {
      trace(' ERROR '.error() + ' SetCharacterSongEvent: Failed to create character "${characterId}": $e');
      return null;
    }

    if (character != null) pool.set(key, character);
    return character;
  }

  function isOnStage(character:BaseCharacter):Bool
  {
    return stage.getBoyfriend() == character || stage.getDad() == character || stage.getGirlfriend() == character;
  }

  /**
   * In gameplay, makes sure the event is working with the current PlayState stage.
   */
  function usePlayStateStage():Bool
  {
    var playState:Null<PlayState> = PlayState.instance;
    if (playState == null || playState.currentStage == null || playState.isMinimalMode) return false;

    if (stage != playState.currentStage) attachStage(playState.currentStage);
    return true;
  }

  function isPlayStateStage():Bool
  {
    return stage != null && stage == PlayState.instance?.currentStage;
  }

  /**
   * Moves the camera to the new character, if it was looking at the old one.
   */
  function refocusCamera(oldFocus:FlxPoint, newCharacter:BaseCharacter):Void
  {
    var follow:Null<FlxObject> = editorCameraFollow;
    if (isPlayStateStage())
    {
      var playState:PlayState = PlayState.instance;
      if (playState.cameraFollowTween != null && playState.cameraFollowTween.active) return;
      follow = playState.cameraFollowPoint;
    }
    if (follow == null) return;

    if (Math.abs(follow.x - oldFocus.x) <= CAMERA_FOCUS_EPSILON && Math.abs(follow.y - oldFocus.y) <= CAMERA_FOCUS_EPSILON)
    {
      follow.setPosition(newCharacter.cameraFocusPoint.x, newCharacter.cameraFocusPoint.y);
    }
  }

  static function getSlotKey(slot:CharacterType):String
  {
    return switch (slot)
    {
      case BF:
        'bf';
      case DAD:
        'dad';
      case GF:
        'gf';
      default:
        'other';
    }
  }

  static inline function getPoolKey(slot:CharacterType, characterId:String):String
  {
    return '${getSlotKey(slot)}:${characterId}';
  }

  public static function getOptions(data:SongEventData):SetCharacterOptions
  {
    return {
      continueSing: data.getBool('continueSing') ?? DEFAULT_CONTINUE_SING,
      moveCamera: data.getBool('moveCamera') ?? DEFAULT_MOVE_CAMERA,
      copyOffset: data.getBool('copyOffset') ?? DEFAULT_COPY_OFFSET,
    };
  }

  /**
   * The character a slot should have at `time`, for editor previews.
   */
  public static function getCharacterIdAt(events:Array<SongEventData>, slot:CharacterType, time:Float, defaultId:String, ?conductor:Conductor):String
  {
    var result:String = defaultId;
    var latestTime:Float = Math.NEGATIVE_INFINITY;
    for (change in collectChanges(events, conductor))
    {
      if (change.slot != slot || change.time > time || change.time < latestTime) continue;
      latestTime = change.time;
      result = change.characterId;
    }
    return result;
  }

  public static function parseChange(data:SongEventData, ?conductor:Conductor):Null<CharacterChange>
  {
    if (data == null || data.eventKind != EVENT_ID) return null;

    var slot:Null<CharacterType> = resolveSlot(data.value?.char);
    var characterId:Null<String> = getCharacterId(data);
    if (slot == null || characterId == null) return null;

    return {
      time: data.getActivationTime(conductor),
      slot: slot,
      characterId: characterId
    };
  }

  public static function collectChanges(events:Array<SongEventData>, ?conductor:Conductor):Array<CharacterChange>
  {
    var changes:Array<CharacterChange> = [];
    for (eventData in events)
    {
      var change:Null<CharacterChange> = parseChange(eventData, conductor);
      if (change != null) changes.push(change);
    }
    return changes;
  }

  public static function getCharacterId(data:SongEventData):Null<String>
  {
    var characterId:String = data.getString('id')?.trim() ?? '';
    return characterId == '' ? null : characterId;
  }

  public static function resolveSlot(raw:Dynamic):Null<CharacterType>
  {
    if (raw == null) raw = DEFAULT_CHAR;

    return switch (Std.string(raw).trim().toLowerCase())
    {
      case '0' | 'bf' | 'boyfriend' | 'player':
        BF;
      case '1' | 'dad' | 'opponent':
        DAD;
      case '2' | 'gf' | 'girlfriend':
        GF;
      default:
        null;
    }
  }

  override public function validate(event:SongEventData, chart:SongChartData, ?difficulty:String):Array<String>
  {
    var errors:Array<String> = super.validate(event, chart, difficulty);

    if (resolveSlot(event.value?.char) == null) errors.push('Unknown character slot: ${event.value?.char}');

    var characterId:Null<String> = getCharacterId(event);
    if (characterId == null) errors.push('No character ID specified.');
    else if (!CharacterRegistry.instance.hasEntry(characterId)) errors.push('Character "${characterId}" does not exist.');

    return errors;
  }

  override public function getTitle():String
  {
    return 'Change Character';
  }

  override public function getEventSchema():SongEventSchema
  {
    return new SongEventSchema([
      {
        name: 'char',
        title: 'Target',
        defaultValue: DEFAULT_CHAR,
        type: SongEventFieldType.ENUM,
        keys: ['Player' => 0, 'Opponent' => 1, 'Girlfriend' => 2],
      },
      {
        name: 'id',
        title: 'Character ID',
        defaultValue: DEFAULT_ID,
        type: SongEventFieldType.STRING,
      },
      {
        name: 'advanced',
        title: 'Advanced',
        type: SongEventFieldType.FRAME,
        collapsible: true,
        children: [
          {
            name: 'continueSing',
            title: 'Continue Sing Animation',
            defaultValue: DEFAULT_CONTINUE_SING,
            type: SongEventFieldType.BOOL,
          },
          {
            name: 'moveCamera',
            title: 'Move Camera To New Character',
            defaultValue: DEFAULT_MOVE_CAMERA,
            type: SongEventFieldType.BOOL,
          },
          {
            name: 'copyOffset',
            title: 'Copy Script Position Offset',
            defaultValue: DEFAULT_COPY_OFFSET,
            type: SongEventFieldType.BOOL,
          }
        ]
      }
    ]);
  }
}

typedef SetCharacterOptions =
{
  /**
   * If the old character was singing, the new one plays the same sing animation.
   */
  ?continueSing:Bool,
  /**
   * If the camera was on the old character, it moves to the new one.
   */
  ?moveCamera:Bool,
  /**
   * Applies the position offset scripts gave the old character to the new one.
   */
  ?copyOffset:Bool,
}

typedef CharacterChange =
{
  var time:Float;
  var slot:CharacterType;
  var characterId:String;
}
