package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.data.stage.StageData;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorStageHandler;

/**
 * Edits one of a stage's props.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class EditStagePropCommand implements AssetEditorCommand
{
  /**
   * How close together edits with the same merge key undo as one step, in seconds.
   */
  static final MERGE_TIME:Float = 1.0;

  var stageObject:AssetEditorObject;
  var index:Int;
  var before:StageDataProp;
  var after:StageDataProp;
  var description:String;
  var mergeKey:Null<String>;
  var lastEditTime:Float;

  /**
   * Whether this has been performed before.
   */
  var performed:Bool = false;

  /**
   * @param index The prop's index in the stage data.
   * @param before A copy of the prop, not the prop itself. Same for `after`.
   */
  public function new(stageObject:AssetEditorObject, index:Int, before:StageDataProp, after:StageDataProp, description:String, ?mergeKey:String)
  {
    this.stageObject = stageObject;
    this.index = index;
    this.before = before;
    this.after = after;
    this.description = description;
    this.mergeKey = mergeKey;
    this.lastEditTime = haxe.Timer.stamp();
  }

  public function execute(state:AssetEditorState):Void
  {
    AssetEditorStageHandler.applyStageProp(state, stageObject, index, copyProp(after), performed);
    performed = true;
  }

  public function undo(state:AssetEditorState):Void
  {
    AssetEditorStageHandler.applyStageProp(state, stageObject, index, copyProp(before), true);
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return describeProp(before) != describeProp(after);
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    var nextEdit:Null<EditStagePropCommand> = Std.downcast(next, EditStagePropCommand);
    if (nextEdit == null || mergeKey == null) return false;
    if (nextEdit.mergeKey != mergeKey || nextEdit.stageObject != stageObject || nextEdit.index != index) return false;
    if (nextEdit.lastEditTime - lastEditTime > MERGE_TIME) return false;

    after = nextEdit.after;
    lastEditTime = nextEdit.lastEditTime;
    return true;
  }

  public function toString():String
  {
    return description;
  }

  /**
   * Copy a prop's data.
   */
  public static function copyProp(prop:StageDataProp):StageDataProp
  {
    return Reflect.copy(prop) ?? prop;
  }

  /**
   * The editable fields of a prop as text, to compare two props.
   */
  public static function describeProp(prop:StageDataProp):String
  {
    var scale:String = switch (prop.scale ?? Left(1.0))
    {
      case Left(value): '$value';
      case Right(values): '$values';
    };
    var fields:Array<Dynamic> = [
      prop.name, prop.assetPath, prop.position, prop.zIndex, scale, prop.scroll, prop.alpha, prop.angle, prop.color, prop.blend, prop.flipX, prop.flipY, prop.isPixel,
      prop.danceEvery, prop.startingAnimation, haxe.Json.stringify(prop.animations ?? []), haxe.Json.stringify(prop.atlasSettings)
    ];
    return fields.join('|');
  }
}
#end
