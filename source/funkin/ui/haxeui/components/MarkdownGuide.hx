package funkin.ui.haxeui.components;

import funkin.assets.Assets;
import haxe.ui.behaviours.DataBehaviour;
import haxe.ui.components.Button;
import haxe.ui.components.TabBar;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;
import haxe.ui.data.ArrayDataSource;

using StringTools;

/**
 * A guide for a set of markdown pages, with a list of sections and tabs for each page.
 */
class MarkdownGuide extends HBox
{
  static final ORDER_PREFIX:EReg = ~/^[0-9]+[-_ ]*/;

  /**
   * The folder inside `assets/ui/editors/markdown/` to read sections from.
   */
  @:clonable @:behaviour(RootBehaviour)
  public var root:String;

  var sections:Array<GuideSection> = [];
  var currentSection:Null<GuideSection> = null;
  var rebuildingTabs:Bool = false;

  var sectionList:ListView;
  var tabBar:TabBar;
  var view:MarkdownView;

  public function new()
  {
    super();
    addClass('md-guide');

    sectionList = new ListView();
    sectionList.width = 170;
    sectionList.percentHeight = 100;
    sectionList.addClass('md-guide-sections');
    sectionList.onChange = _ -> onSectionSelected();
    addComponent(sectionList);

    var panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.percentHeight = 100;
    panel.addClass('md-guide-panel');

    tabBar = new TabBar();
    tabBar.percentWidth = 100;
    tabBar.addClass('md-guide-tabs');
    tabBar.onChange = _ -> onTabSelected();
    panel.addComponent(tabBar);

    view = new MarkdownView();
    view.percentWidth = 100;
    view.percentHeight = 100;

    // Links can open pages in other sections, so the list and tabs follow the view.
    view.onChange = _ -> syncToPage(view.currentPage);
    panel.addComponent(view);

    addComponent(panel);
  }

  /**
   * Read the sections of a guide and show its first page.
   * @param id The folder inside `assets/ui/editors/markdown/`.
   */
  public function loadGuide(id:String):Void
  {
    sections = readSections(id);
    currentSection = null;

    var data:ArrayDataSource<Dynamic> = new ArrayDataSource<Dynamic>();
    for (section in sections)
      data.add({text: section.name});
    sectionList.dataSource = data;

    if (sections.length == 0)
    {
      view.showMarkdown('No pages found in `$id`.');
      return;
    }
    selectSection(sections[0], 0);
    view.showPage(sections[0].pages[0].id);
  }

  function readSections(id:String):Array<GuideSection>
  {
    var base:String = '${MarkdownView.MARKDOWN_ROOT}/$id';
    var prefix:String = 'assets/$base/';
    var byFolder:Map<String, GuideSection> = [];
    var result:Array<GuideSection> = [];

    for (path in Assets.listInPath('$base/'))
    {
      var file:String = path.toString();
      if (!file.startsWith(prefix) || !file.endsWith('.md')) continue;
      var relative:String = file.substring(prefix.length, file.length - 3);
      var slash:Int = relative.indexOf('/');

      // Files directly in the root have no section.
      if (slash == -1) continue;

      var folder:String = relative.substr(0, slash);
      var section:Null<GuideSection> = byFolder.get(folder);
      if (section == null)
      {
        section = {folder: folder, name: displayName(folder), pages: []};
        byFolder.set(folder, section);
        result.push(section);
      }
      var fileName:String = relative.substr(relative.lastIndexOf('/') + 1);
      if (section.pages.exists(page -> page.id == '$id/$relative')) continue;
      section.pages.push({id: '$id/$relative', fileName: relative, name: displayName(fileName)});
    }

    result.sort((a, b) -> Reflect.compare(a.folder, b.folder));
    for (section in result)
      section.pages.sort((a, b) -> Reflect.compare(a.fileName, b.fileName));
    return result;
  }

  function selectSection(section:GuideSection, pageIndex:Int):Void
  {
    var rebuilt:Bool = currentSection != section;
    if (rebuilt)
    {
      currentSection = section;
      var index:Int = sections.indexOf(section);
      if (sectionList.selectedIndex != index) sectionList.selectedIndex = index;

      // Removing and adding tabs fires change events, which must not open pages.
      rebuildingTabs = true;
      while (tabBar.tabCount > 0)
        tabBar.removeTab(0);
      for (page in section.pages)
      {
        var tab:Button = new Button();
        tab.text = page.name;
        tabBar.addComponent(tab);
      }
      rebuildingTabs = false;
    }
    if (rebuilt || tabBar.selectedIndex != pageIndex)
    {
      rebuildingTabs = true;
      if (rebuilt) tabBar.selectedIndex = -1;
      tabBar.selectedIndex = pageIndex;
      rebuildingTabs = false;
    }
  }

  function onSectionSelected():Void
  {
    var index:Int = sectionList.selectedIndex;
    if (index < 0 || index >= sections.length) return;
    var section:GuideSection = sections[index];
    if (section == currentSection) return;
    selectSection(section, 0);
    view.showPage(section.pages[0].id);
  }

  function onTabSelected():Void
  {
    if (rebuildingTabs || currentSection == null) return;
    var index:Int = tabBar.selectedIndex;
    if (index < 0 || index >= currentSection.pages.length) return;
    var page:GuidePage = currentSection.pages[index];
    if (page.id == view.currentPage) return;
    view.showPage(page.id);
  }

  function syncToPage(pageId:Null<String>):Void
  {
    if (pageId == null) return;
    for (section in sections)
    {
      for (index => page in section.pages)
      {
        if (page.id != pageId) continue;
        selectSection(section, index);
        return;
      }
    }
  }

  /**
   * `02-placing-notes` becomes `Placing Notes`.
   */
  static function displayName(fileName:String):String
  {
    var words:Array<String> = ORDER_PREFIX.replace(fileName, '').replace('_', ' ').replace('-', ' ').split(' ');
    return [for (word in words) if (word.length > 0) word.charAt(0).toUpperCase() + word.substr(1)].join(' ');
  }
}

private typedef GuideSection =
{
  folder:String,
  name:String,
  pages:Array<GuidePage>
}

private typedef GuidePage =
{
  id:String,
  fileName:String,
  name:String
}

@:dox(hide)
@:noCompletion
private class RootBehaviour extends DataBehaviour
{
  override function validateData():Void
  {
    if (_value == null || _value.isNull) return;
    var guide:MarkdownGuide = cast _component;
    guide.loadGuide(_value.toString());
  }
}
