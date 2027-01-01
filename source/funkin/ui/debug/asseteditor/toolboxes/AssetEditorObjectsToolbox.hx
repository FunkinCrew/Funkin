package funkin.ui.debug.asseteditor.toolboxes;

#if FEATURE_ASSET_EDITOR
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.data.stage.StageRegistry;
import funkin.play.stage.Stage;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.ui.debug.asseteditor.AssetEditorObject.AssetEditorObjectCategory;
import haxe.ui.components.Image;
import haxe.ui.components.Button;
import funkin.ui.debug.asseteditor.components.AssetEditorNewNoteStyleDialog;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.events.MouseEvent;

typedef AssetEditorObjectEntry =
{
  var category:AssetEditorObjectCategory;
  var id:String;
  var name:String;
}

/**
 * The toolbox which lists every stage and character in the game.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/asset-editor/toolboxes/objects.xml'))
class AssetEditorObjectsToolbox extends AssetEditorBaseToolbox
{
  static final CATEGORIES:Array<AssetEditorObjectCategory> = [STAGE, CHARACTER, NOTESTYLE];
  static final ROW_STYLE:String = 'padding: 4px; padding-left: 26px; background-opacity: 0;';
  static final HEADER_STYLE:String = 'padding: 4px; padding-top: 12px; background-opacity: 0; border-bottom: 1px solid #555555;';
  static final SELECTED_STYLE:String = 'background-color: #3C8DF0; background-opacity: 0.45;';
  static final HOVER_STYLE:String = 'background-color: #888888; background-opacity: 0.2;';
  static final DIM_STYLE:String = 'color: #888888;';
  static final UNSAVED_STYLE:String = 'color: #E0A040;';
  static final LOADED_STYLE:String = 'color: #66CC66;';
  static final EXPANDED_ICON:String = 'haxeui-core/styles/shared/expanded-blue.png';
  static final COLLAPSED_ICON:String = 'haxeui-core/styles/shared/collapsed-blue.png';

  var objectsSearch:TextField;
  var objectsToolboxRows:VBox;
  var entries:Map<AssetEditorObjectCategory, Array<AssetEditorObjectEntry>> = [];
  var collapsedCategories:Map<AssetEditorObjectCategory, Bool> = [STAGE => true, CHARACTER => true, NOTESTYLE => true];

  public var selectedObject(default, null):Null<AssetEditorObjectEntry> = null;

  /**
   * The rows which highlight under the mouse, with their normal style.
   */
  var hoverRows:Array<{row:HBox, style:String}> = [];

  var hoveredRow:Null<HBox> = null;

  public function new(assetEditorState2:AssetEditorState)
  {
    super(assetEditorState2);

    objectsToolboxRows.registerEvent(MouseEvent.MOUSE_MOVE, (event:MouseEvent) -> updateHover(event.screenX, event.screenY));
    objectsToolboxRows.registerEvent(MouseEvent.MOUSE_OUT, _ -> updateHover(null, null));
    objectsSearch.onChange = _ -> rebuildList();

    var newStyle = new Button();
    newStyle.text = 'New Note Style';
    newStyle.onClick = _ ->
    {
      var dialog = new AssetEditorNewNoteStyleDialog(assetEditorState,
        id -> assetEditorState.createdNoteStyles.exists(id) || NoteStyleRegistry.instance.listEntryIds().contains(id),
        (name, author, fallback) -> assetEditorState.makeNoteStyleData(name, author, fallback));
      dialog.showDialog();
    };
    objectsSearch.parentComponent.addComponentAt(newStyle, objectsSearch.parentComponent.getComponentIndex(objectsSearch) + 1);
    reloadEntries();
  }

  /**
   * Read every object from the registries.
   */
  function loadEntries():Void
  {
    var stages:Array<AssetEditorObjectEntry> = [];
    for (stageId in StageRegistry.instance.listEntryIds())
    {
      var stage:Null<Stage> = StageRegistry.instance.fetchEntry(stageId);
      stages.push({
        category: STAGE,
        id: stageId,
        name: stage?.stageName ?? stageId
      });
    }

    var characters:Array<AssetEditorObjectEntry> = [];
    for (charId in CharacterRegistry.instance.listEntryIds())
    {
      var charData:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
      characters.push({
        category: CHARACTER,
        id: charId,
        name: charData?.name ?? charId
      });
    }

    var noteStyles:Array<AssetEditorObjectEntry> = [];
    for (noteStyleId in NoteStyleRegistry.instance.listEntryIds())
    {
      var styleData = NoteStyleRegistry.instance.fetchEntry(noteStyleId)?._data;
      noteStyles.push({category: NOTESTYLE, id: noteStyleId, name: styleData?.name ?? noteStyleId});
    }

    for (id => object in assetEditorState.createdNoteStyles)
    {
      noteStyles.push({category: NOTESTYLE, id: id, name: object.noteStyleData?.name ?? id});
    }

    for (list in [stages, characters, noteStyles])
    {
      list.sort((a, b) -> Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
    }

    entries.set(STAGE, stages);
    entries.set(CHARACTER, characters);
    entries.set(NOTESTYLE, noteStyles);
  }

  /**
   * What's typed in the search bar, trimmed.
   */
  function getSearchText():String
  {
    return (objectsSearch.text ?? '').trim();
  }

  /**
   * Rebuild the list, filtered by the search bar.
   */
  function rebuildList():Void
  {
    shownEntries = describeEntries();
    objectsToolboxRows.removeAllComponents();
    hoverRows = [];
    hoveredRow = null;

    var search:String = getSearchText();
    var query:String = search.toLowerCase();
    var isSearching:Bool = query.length > 0;
    var anyShown:Bool = false;

    for (category in CATEGORIES)
    {
      var matches:Array<AssetEditorObjectEntry> = (entries.get(category) ?? []).filter(entry -> matchesQuery(entry, query));

      // Hide categories with no results while searching.
      if (isSearching && matches.length == 0) continue;
      anyShown = true;

      var expanded:Bool = isSearching || !collapsedCategories.exists(category);
      objectsToolboxRows.addComponent(buildCategoryRow(category, matches.length, expanded));

      if (!expanded) continue;
      for (entry in matches) objectsToolboxRows.addComponent(buildObjectRow(entry));
    }

    if (!anyShown)
    {
      var empty:Label = new Label();
      empty.text = 'No objects match "$search".';
      empty.styleString = DIM_STYLE + ' padding: 4px;';
      objectsToolboxRows.addComponent(empty);
    }
  }

  function matchesQuery(entry:AssetEditorObjectEntry, query:String):Bool
  {
    if (query.length == 0) return true;
    return entry.name.toLowerCase().indexOf(query) != -1 || entry.id.toLowerCase().indexOf(query) != -1;
  }

  function buildCategoryRow(category:AssetEditorObjectCategory, count:Int, expanded:Bool):HBox
  {
    var row:HBox = makeRow(HEADER_STYLE, false);

    var icon:Image = new Image();
    icon.resource = expanded ? EXPANDED_ICON : COLLAPSED_ICON;
    icon.verticalAlign = 'center';
    row.addComponent(icon);

    var name:Label = new Label();
    name.text = categoryName(category).toUpperCase();
    name.styleString = 'font-bold: true; color: #8FB8F0;';
    name.percentWidth = 100;
    row.addComponent(name);

    var info:Label = new Label();
    info.text = '$count';
    info.styleString = DIM_STYLE;
    row.addComponent(info);

    row.onClick = _ ->
    {
      // Every category is open while searching.
      if (getSearchText().length > 0) return;

      if (collapsedCategories.exists(category)) collapsedCategories.remove(category);
      else
        collapsedCategories.set(category, true);
      rebuildList();
    };
    return row;
  }

  function buildObjectRow(entry:AssetEditorObjectEntry):HBox
  {
    var selected:Bool = selectedObject != null && selectedObject.category == entry.category && selectedObject.id == entry.id;
    var row:HBox = makeRow(ROW_STYLE, selected);

    var name:Label = new Label();
    name.text = entry.name;
    name.percentWidth = 100;
    row.addComponent(name);

    var id:Label = new Label();
    id.text = entry.id;
    id.styleString = DIM_STYLE;
    if (entry.category == CHARACTER && assetEditorState.hasUnsavedChanges(entry.id))
    {
      id.text += ' (unsaved)';
      id.styleString = UNSAVED_STYLE;
    }
    else if (entry.category == STAGE && assetEditorState.getLoadedStage()?.id == entry.id)
    {
      name.styleString = LOADED_STYLE;
      row.tooltip = 'This stage is loaded.';
    }
    row.addComponent(id);

    row.onClick = _ ->
    {
      selectedObject = entry;
      rebuildList();

      switch (entry.category)
      {
        case CHARACTER:
          assetEditorState.beginCharacterPlacement(entry.id);
        case STAGE:
          assetEditorState.cancelPlacement();
          assetEditorState.requestStage(entry.id);
        case NOTESTYLE:
          assetEditorState.selectNoteStyle(entry.id);
      }
    };
    return row;
  }

  /**
   * Deselect the selected object, without starting or stopping placement.
   */
  public function clearSelection():Void
  {
    if (selectedObject == null) return;
    selectedObject = null;
    rebuildList();
  }

  /**
   * Update the name of a character in the list.
   */
  public function refreshCharacter(charId:String):Void
  {
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    for (entry in entries.get(CHARACTER) ?? [])
    {
      if (entry.id == charId && data != null) entry.name = data.name;
    }
    rebuildListIfChanged();
  }

  /**
   * Read every object from the registries again.
   */
  public function reloadEntries():Void
  {
    loadEntries();
    rebuildListIfChanged();
  }

  var shownEntries:String = '';
  function rebuildListIfChanged():Void
  {
    if (describeEntries() != shownEntries) rebuildList();
  }

  function describeEntries():String
  {
    var parts:Array<String> = [];
    for (category => list in entries)
    {
      for (entry in list) parts.push('$category:${entry.id}:${entry.name}:${entry.category == CHARACTER && assetEditorState.hasUnsavedChanges(entry.id)}');
    }
    return parts.join('|');
  }

  /**
   * Select an object in the list and show it, without starting placement.
   */
  public function selectEntry(category:AssetEditorObjectCategory, id:String):Void
  {
    for (entry in entries.get(category) ?? [])
    {
      if (entry.id != id) continue;
      selectedObject = entry;
      collapsedCategories.remove(category);
      rebuildList();
      return;
    }
  }

  static function categoryName(category:AssetEditorObjectCategory):String
  {
    return switch (category)
    {
      case STAGE: 'Stages';
      case CHARACTER: 'Characters';
      case NOTESTYLE: 'Notestyles';
    }
  }

  function makeRow(style:String, selected:Bool):HBox
  {
    var row:HBox = new HBox();
    row.percentWidth = 100;
    row.styleString = selected ? style + SELECTED_STYLE : style;
    if (!selected) hoverRows.push({
      row: row,
      style: style
    });
    return row;
  }

  /**
   * Highlight the row under the mouse.
   */
  function updateHover(screenX:Null<Float>, screenY:Null<Float>):Void
  {
    var target:Null<HBox> = null;
    if (screenX != null) for (entry in hoverRows)
    {
      if (entry.row.hitTest(screenX, screenY))
      {
        target = entry.row;
        break;
      }
    }
    if (target == hoveredRow) return;

    for (entry in hoverRows)
    {
      if (entry.row == hoveredRow) entry.row.styleString = entry.style;
      else if (entry.row == target) entry.row.styleString = entry.style + HOVER_STYLE;
    }
    hoveredRow = target;
  }

  override public function refresh():Void
  {
    super.refresh();

    rebuildList();
  }

  public static function build(assetEditorState:AssetEditorState):AssetEditorObjectsToolbox
  {
    return new AssetEditorObjectsToolbox(assetEditorState);
  }
}
#end
