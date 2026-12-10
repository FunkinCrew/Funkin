package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import funkin.data.stage.StageData;
import funkin.data.stage.StageRegistry;
import funkin.ui.debug.asseteditor.handlers.AssetEditorStageHandler;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.dialogs.Dialog;

/**
 * The dialog for making an empty stage.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/asset-editor/dialogs/new-stage.xml'))
class AssetEditorNewStageDialog extends Dialog
{
  static final VALID_ID:EReg = ~/^[A-Za-z0-9_-]+$/;

  var newStageName:TextField;
  var newStageId:TextField;
  var newStageZoom:NumberStepper;
  var newStageError:Label;
  var newStageCancel:Button;
  var newStageCreate:Button;

  var assetEditorState:AssetEditorState;

  public function new(assetEditorState:AssetEditorState)
  {
    super();
    this.assetEditorState = assetEditorState;
    this.closable = true;

    // The ID follows the name until one is typed.
    newStageName.onChange = function(_)
    {
      newStageId.placeholder = idFromName(getName()) ?? 'my-stage';
    };
    newStageCancel.onClick = _ -> hideDialog(DialogButton.CANCEL);
    newStageCreate.onClick = _ -> createStage();
  }

  function getName():String
  {
    return (newStageName.text ?? '').trim();
  }

  /**
   * Turn a stage name into an ID. `Big Bob's Place` becomes `big-bobs-place`.
   */
  static function idFromName(name:String):Null<String>
  {
    var id:String = ~/[^a-z0-9_-]+/g.replace(~/'/g.replace(name.toLowerCase(), ''), '-');
    id = ~/^-+|-+$/g.replace(id, '');
    return id.length > 0 ? id : null;
  }

  static function makeCharacter(zIndex:Int, position:Array<Float>, cameraOffsets:Array<Float>):StageDataCharacter
  {
    return {
      zIndex: zIndex,
      position: position,
      scale: 1,
      cameraOffsets: cameraOffsets,
      scroll: [1, 1],
      alpha: 1.0,
      angle: 0.0
    };
  }

  function createStage():Void
  {
    var name:String = getName();
    var typedId:String = (newStageId.text ?? '').trim();
    var stageId:Null<String> = typedId.length > 0 ? typedId : idFromName(name);

    if (stageId == null)
    {
      newStageError.text = 'Give the stage a name or an ID.';
      return;
    }
    if (!VALID_ID.match(stageId))
    {
      newStageError.text = 'IDs can only have letters, numbers, - and _.';
      return;
    }
    if (StageRegistry.instance.hasEntry(stageId))
    {
      newStageError.text = 'A stage called "$stageId" already exists.';
      return;
    }

    var data:StageData = new StageData();
    data.name = name.length > 0 ? name : stageId;
    data.cameraZoom = newStageZoom.pos;
    // The constructor leaves out fields the game reads when placing characters.
    // Positions are from the main stage.
    data.characters = {
      bf: makeCharacter(300, [989.5, 885], [-100, -100]),
      dad: makeCharacter(200, [335, 885], [150, -100]),
      gf: makeCharacter(100, [751.5, 787], [0, 0])
    };

    if (!AssetEditorStageHandler.createStage(assetEditorState, stageId, data))
    {
      newStageError.text = 'Couldn\'t make the stage.';
      return;
    }
    hideDialog(DialogButton.APPLY);
  }
}
#end
