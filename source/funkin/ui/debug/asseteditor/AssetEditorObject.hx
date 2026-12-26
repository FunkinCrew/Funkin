package funkin.ui.debug.asseteditor;

#if FEATURE_ASSET_EDITOR
import flixel.FlxSprite;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;
import funkin.data.notestyle.NoteStyleData;

enum AssetEditorObjectCategory
{
  STAGE;
  CHARACTER;
  NOTESTYLE;
}

/**
 * An object in the Asset Editor.
 */
class AssetEditorObject
{
  public final category:AssetEditorObjectCategory;

  /**
   * The registry ID of the object.
   */
  public final id:String;

  /**
   * The sprite used to display the object.
   */
  public final sprite:FlxSprite;

  /**
   * The editable Note Style data.
   * Null for objects that aren't Note Styles.
   */
  public var noteStyleData:Null<NoteStyleData> = null;

  /**
   * The layer of the object. Higher numbers draw on top.
   */
  public var zIndex(get, set):Int;

  function get_zIndex():Int
  {
    return sprite.zIndex;
  }

  function set_zIndex(value:Int):Int
  {
    sprite.zIndex = value;
    if (parentStage == null) layerCompanions();
    return value;
  }

  /**
   * Whether the object was taken out of the editor.
   * Kept for undo.
   */
  public var removed:Bool = false;

  /**
   * The stage this object is in, if any.
   */
  public var parentStage:Null<Stage> = null;

  /**
   * Sprites that come in with a character.
   */
  public var companions:Array<FlxSprite> = [];

  /**
   * Each companion's layer relative to the character's.
   */
  public var companionZOffsets:Array<Int> = [];

  /**
   * Move the object and its companions.
   */
  public function moveTo(x:Float, y:Float):Void
  {
    var dx:Float = x - sprite.x;
    var dy:Float = y - sprite.y;

    sprite.setPosition(x, y);

    for (companion in companions)
    {
      companion.x += dx;
      companion.y += dy;
    }
  }

  /**
   * Put the companions on the layers around the character.
   */
  public function layerCompanions():Void
  {
    for (i => companion in companions)
      companion.zIndex = zIndex + (companionZOffsets[i] ?? 0);
  }

  public var alive(get, never):Bool;

  function get_alive():Bool
  {
    return !removed && sprite.alive && sprite.exists;
  }

  /**
   * The character, if this object is one.
   */
  public var character(get, never):Null<BaseCharacter>;

  function get_character():Null<BaseCharacter>
  {
    return category == CHARACTER ? cast sprite : null;
  }

  public function new(
    category:AssetEditorObjectCategory,
    id:String,
    sprite:FlxSprite,
    ?noteStyleData:NoteStyleData
  )
  {
    this.category = category;
    this.id = id;
    this.sprite = sprite;
    this.noteStyleData = noteStyleData;
  }
}
#end
