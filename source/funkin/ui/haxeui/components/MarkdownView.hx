package funkin.ui.haxeui.components;

import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.ui.haxeui.markdown.MarkdownCodeLabel;
import funkin.ui.haxeui.markdown.MarkdownItalicLabel;
import funkin.ui.haxeui.markdown.MarkdownParser;
import funkin.ui.haxeui.markdown.MarkdownRichLabel;
import funkin.util.WindowUtil;
import haxe.io.Path;
import haxe.ui.Toolkit;
import haxe.ui.behaviours.DataBehaviour;
import haxe.ui.components.CheckBox;
import haxe.ui.components.HorizontalRule;
import haxe.ui.components.Image;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.core.Component;
import haxe.ui.events.MouseEvent;
import haxe.ui.events.UIEvent;

using StringTools;

/**
 * A component that shows a markdown page from the assets folder, with navigation and links.
 */
class MarkdownView extends VBox
{
  public static final MARKDOWN_ROOT:String = 'ui/editors/markdown';
  /**
   * The most of a row a side image can take, from 0 to 1.
   */
  static final SIDE_IMAGE_WIDTH:Float = 0.4;

  /**
   * The most of the visible height an image can take, from 0 to 1, so a tall screenshot never fills the whole view.
   */
  static final MAX_IMAGE_HEIGHT:Float = 0.6;

  static final BULLETS:Array<String> = ['•', '-', '•'];

  /**
   * The page to show when the component is first created. Relative to `assets/ui/editors/markdown/` and without `.md`.
   */
  @:clonable @:behaviour(PageBehaviour)
  public var page:String;

  /**
   * The page currently shown, relative to `assets/ui/editors/markdown/` and without `.md`.
   */
  public var currentPage(default, null):Null<String> = null;

  var anchors:Map<String, Component> = [];
  var images:Array<Image> = [];
  var parser:MarkdownParser = new MarkdownParser();
  var scroll:ScrollView;
  var content:Null<VBox> = null;

  /**
   * Pages already built, so showing one again only swaps it in.
   */
  var pageCache:Map<String, CachedPage> = [];

  /**
   * Whether the shown content is in `pageCache`, otherwise it is thrown away when replaced.
   */
  var contentCached:Bool = false;

  public function new()
  {
    super();
    addClass('md-view');

    scroll = new ScrollView();
    scroll.percentWidth = 100;
    scroll.percentHeight = 100;
    scroll.percentContentWidth = 100;
    scroll.addClass('md-scroll');

    scroll.registerEvent(UIEvent.RESIZE, _ -> fitImages());

    addComponent(scroll);
  }

  /**
   * Load and show a page.
   * @param id The page, relative to `assets/ui/editors/markdown/`, with or without `.md`.
   * @return Whether the page was found.
   */
  public function showPage(id:String):Bool
  {
    id = normalizePage(id);
    var cached:Null<CachedPage> = pageCache.get(id);
    if (cached != null)
    {
      currentPage = id;
      attach(cached.content, cached.anchors, cached.images, true);
      scroll.vscrollPos = 0;
      dispatch(new UIEvent(UIEvent.CHANGE));
      return true;
    }

    var path:AssetPath = Paths.file('$MARKDOWN_ROOT/$id', 'md', false);
    currentPage = id;
    if (!path.exists())
    {
      trace('[MarkdownView] Page not found: $path');
      showError('Page not found: $id');
      return false;
    }
    showMarkdown(Assets.getText(path), id);
    if (content != null)
    {
      pageCache.set(id, {content: content, anchors: anchors, images: images});
      contentCached = true;
    }
    return true;
  }

  /**
   * Show a page from a markdown string.
   * @param text The markdown source.
   * @param basePage The page that relative links and images resolve from.
   */
  public function showMarkdown(text:String, basePage:String = ''):Void
  {
    currentPage = normalizePage(basePage);
    render(parser.parseDocument(text));
    scroll.vscrollPos = 0;
    dispatch(new UIEvent(UIEvent.CHANGE));
  }

  /**
   * Scroll so a heading is at the top of the view.
   * @param anchor The heading's anchor, the GitHub style slug of its text, without the `#`.
   */
  public function scrollToAnchor(anchor:String):Void
  {
    var target:Null<Component> = anchors.get(anchor.toLowerCase());
    if (target == null) return;
    var heading:Component = target;
    Toolkit.callLater(function()
    {
      scroll.validateNow();
      if (content != null) scroll.vscrollPos = heading.screenTop - content.screenTop;
    });
  }

  /**
   * Resolve a link to a page id, or null if it is a web link.
   * @param url The link target as written in the markdown.
   * @return The page id with its `#anchor` if it had one, or null for web links, `#anchor` only links
   *   and paths that leave the markdown folder.
   */
  public function resolveLink(url:String):Null<String>
  {
    if (url.startsWith('#') || url.indexOf('://') != -1) return null;
    var hash:Int = url.indexOf('#');
    var target:String = hash == -1 ? url : url.substr(0, hash);
    var anchor:String = hash == -1 ? '' : url.substr(hash);
    var resolved:Null<String> = target.startsWith('/') ? normalizePath(target.substr(1)) : normalizePath(Path.join([pageDirectory(), target]));
    if (resolved == null) return null;
    return normalizePage(resolved) + anchor;
  }

  /**
   * Follow a link: `#heading` scrolls, web links open in the browser, markdown links show that page.
   * @param url The link target as written in the markdown.
   */
  function clickLink(url:String):Void
  {
    if (url.startsWith('#'))
    {
      scrollToAnchor(url.substr(1));
      return;
    }
    if (url.startsWith('http://') || url.startsWith('https://'))
    {
      WindowUtil.openURL(url);
      return;
    }
    var resolved:Null<String> = resolveLink(url);
    if (resolved == null)
    {
      trace('[MarkdownView] Link leaves the markdown folder: $url');
      return;
    }
    var hash:Int = resolved.indexOf('#');
    if (hash == -1)
    {
      showPage(resolved);
      return;
    }
    if (showPage(resolved.substr(0, hash))) scrollToAnchor(resolved.substr(hash + 1));
  }

  function render(blocks:Array<MarkdownBlock>):Void
  {
    var page:VBox = createContent();
    var pageAnchors:Map<String, Component> = [];
    var pageImages:Array<Image> = [];
    anchors = pageAnchors;
    images = pageImages;
    renderBlocks(blocks, page, 0);
    attach(page, pageAnchors, pageImages, false);
  }

  function showError(message:String):Void
  {
    var page:VBox = createContent();
    var label:Label = new Label();
    label.text = message;
    label.addClass('md-missing');
    page.addComponent(label);
    attach(page, [], [], false);
    dispatch(new UIEvent(UIEvent.CHANGE));
  }

  function createContent():VBox
  {
    var page:VBox = new VBox();
    page.percentWidth = 100;
    page.addClass('md-content');
    return page;
  }

  /**
   * Swap the shown content. Content that isn't cached is thrown away.
   */
  function attach(page:VBox, pageAnchors:Map<String, Component>, pageImages:Array<Image>, cached:Bool):Void
  {
    if (content == page) return;
    if (content != null) scroll.removeComponent(content, !contentCached);
    content = page;
    contentCached = cached;
    anchors = pageAnchors;
    images = pageImages;
    scroll.addComponent(page);
    Toolkit.callLater(fitImages);
  }

  override function destroyComponent():Void
  {
    // Cached pages that aren't shown are not children, so nothing else frees them.
    for (cached in pageCache)
    {
      if (cached.content != content) cached.content.disposeComponent();
    }
    pageCache.clear();
    super.destroyComponent();
  }

  function renderBlocks(blocks:Array<MarkdownBlock>, parent:Component, depth:Int):Void
  {
    var i:Int = 0;
    while (i < blocks.length)
    {
      var block:MarkdownBlock = blocks[i];
      i++;
      switch (block)
      {
        case Heading(level, inlines, anchor):
          var heading:Component = renderInlines(inlines, parent, ['md-text', 'md-heading', 'md-h$level']);
          heading.addClass('md-heading-box');
          if (level <= 2) heading.addClass('md-heading-underline');
          if (!anchors.exists(anchor)) anchors.set(anchor, heading);

        case Paragraph(inlines):
          var lone:Null<Component> = null;
          var side:String = '';
          if (inlines.length == 1)
          {
            switch (inlines[0])
            {
              case Image(src, alt, title):
                lone = createImage(src, alt, null);
                side = title.toLowerCase();
              default:
            }
          }
          if (lone != null && (side == 'left' || side == 'right'))
          {
            // A `"left"` or `"right"` image sits beside everything after it, up to the next heading.
            var end:Int = i;
            while (end < blocks.length && !blocks[end].match(Heading(_, _, _)))
              end++;
            var row:HBox = new HBox();
            row.percentWidth = 100;
            row.addClass('md-side');
            lone.addClass('md-image-side');
            var body:VBox = new VBox();
            body.percentWidth = 100;
            body.addClass('md-side-body');
            // The row has no width until it is laid out, so the image fits itself again once it is.
            var sideImage:Component = lone;
            row.registerEvent(UIEvent.RESIZE, _ -> if (Std.isOfType(sideImage, Image)) fitImage(cast sideImage));
            if (side == 'left') row.addComponent(lone);
            row.addComponent(body);
            if (side == 'right') row.addComponent(lone);
            parent.addComponent(row);
            renderBlocks(blocks.slice(i, end), body, depth);
            i = end;
          }
          else if (lone != null) parent.addComponent(lone);
          else
            renderInlines(inlines, parent, ['md-text']);

        case BlockQuote(inner):
          var box:VBox = new VBox();
          box.percentWidth = 100;
          box.addClass('md-quote');
          parent.addComponent(box);
          renderBlocks(inner, box, depth);

        case Callout(kind, inner):
          var box:VBox = new VBox();
          box.percentWidth = 100;
          box.addClasses(['md-quote', 'md-callout', 'md-callout-$kind']);
          var title:Label = new Label();
          title.text = kind.charAt(0).toUpperCase() + kind.substr(1);
          title.addClasses(['md-callout-title', 'md-callout-title-$kind']);
          box.addComponent(title);
          parent.addComponent(box);
          renderBlocks(inner, box, depth);

        case ListBlock(ordered, start, items):
          var list:VBox = new VBox();
          list.percentWidth = 100;
          list.addClass('md-list');
          for (index => item in items)
          {
            var row:HBox = new HBox();
            row.percentWidth = 100;
            row.addClass('md-list-item');
            if (item.checked != null)
            {
              var check:CheckBox = new CheckBox();
              check.selected = item.checked;
              check.disabled = true;
              check.addClass('md-list-check');
              row.addComponent(check);
            }
            else
            {
              var marker:Label = new Label();
              marker.text = ordered ? '${start + index}.' : BULLETS[depth % BULLETS.length];
              marker.addClasses(['md-text', 'md-list-marker']);
              row.addComponent(marker);
            }
            var body:VBox = new VBox();
            body.percentWidth = 100;
            body.addClass('md-list-body');
            row.addComponent(body);
            renderBlocks(item.blocks, body, depth + 1);
            list.addComponent(row);
          }
          parent.addComponent(list);

        case CodeBlock(language, code):
          var box:VBox = new VBox();
          box.percentWidth = 100;
          box.addClass('md-code-block');
          var label:MarkdownCodeLabel = new MarkdownCodeLabel();
          label.language = language;
          label.text = code;
          label.percentWidth = 100;
          label.wordWrap = true;
          label.addClass('md-code-text');
          box.addComponent(label);
          parent.addComponent(box);

        case Table(header, alignments, rows):
          var table:VBox = new VBox();
          table.percentWidth = 100;
          table.addClass('md-table');
          table.addComponent(createTableRow(header, alignments, 'md-table-header'));
          for (index => row in rows)
            table.addComponent(createTableRow(row, alignments, index % 2 == 0 ? 'md-table-row' : 'md-table-row-alt'));
          parent.addComponent(table);

        case Rule:
          var rule:HorizontalRule = new HorizontalRule();
          rule.percentWidth = 100;
          rule.addClass('md-rule');
          parent.addComponent(rule);
      }
    }
  }

  function createTableRow(cells:Array<Array<MarkdownInline>>, alignments:Array<String>, rowClass:String):Component
  {
    var isHeader:Bool = rowClass == 'md-table-header';
    var row:HBox = new HBox();
    row.percentWidth = 100;
    row.addClass(rowClass);
    var width:Float = 100 / cells.length;
    for (i => cell in cells)
    {
      var box:VBox = new VBox();
      box.percentWidth = width;
      box.addClass('md-table-cell');
      renderInlines(cell, box, isHeader ? ['md-text', 'md-bold'] : ['md-text'], alignments[i] ?? 'left');
      row.addComponent(box);
    }
    return row;
  }

  /**
   * Render a list of inline elements into a component.
   */
  function renderInlines(inlines:Array<MarkdownInline>, parent:Component, classes:Array<String>, align:String = 'left'):Component
  {
    if (isPlain(inlines))
    {
      var label:Label = new Label();
      label.text = plainLines(inlines);
      label.percentWidth = 100;
      label.wordWrap = true;
      label.textAlign = align;
      label.addClasses(classes);
      parent.addComponent(label);
      return label;
    }

    if (MarkdownRichLabel.canShow(inlines))
    {
      var rich:MarkdownRichLabel = new MarkdownRichLabel();
      rich.percentWidth = 100;
      rich.wordWrap = true;
      rich.textAlign = align;
      rich.addClasses(classes);
      rich.setInlines(inlines);
      rich.onLinkClicked = clickLink;
      parent.addComponent(rich);
      return rich;
    }

    var flow:HBox = new HBox();
    flow.continuous = true;
    flow.percentWidth = 100;
    flow.addClass('md-flow');

    var pieces:Array<Piece> = [];
    flatten(inlines, classes, null, pieces);

    var current:Array<Component> = [];
    var linkGroups:Map<String, Array<Component>> = [];
    var linkId:Int = 0;
    var lastUrl:Null<String> = null;
    function endWord():Void
    {
      if (current.length == 0) return;
      // Keep links connected between words
      var last:Component = current[current.length - 1];
      var hasBackground:Bool = !last.hasClass('md-link') && (last.hasClass('md-code') || last.hasClass('md-key'));
      if (current.length == 1 && !hasBackground)
      {
        last.addClass('md-space');
        flow.addComponent(last);
      }
      else
      {
        var word:HBox = new HBox();
        word.addClass('md-word');
        if (hasBackground) word.addClass('md-space');
        else
          last.addClass('md-space');
        for (c in current)
          word.addComponent(c);
        flow.addComponent(word);
      }
      current = [];
    }

    for (piece in pieces)
    {
      switch (piece.kind)
      {
        case PieceText | PieceCode | PieceKey:
          // Pieces of the same link hover together.
          if (piece.url != lastUrl) linkId++;
          lastUrl = piece.url;
          var group:Null<Array<Component>> = null;
          if (piece.url != null)
          {
            group = linkGroups.get('$linkId');
            if (group == null)
            {
              group = [];
              linkGroups.set('$linkId', group);
            }
          }
          var parts:Array<String> = piece.kind == PieceText ? piece.text.split(' ') : [piece.text];
          for (i => part in parts)
          {
            if (i > 0) endWord();
            if (part.length == 0) continue;
            var segment:Component = createSegment(part, piece, group);
            if (group != null) group.push(segment);
            current.push(segment);
          }
        case PieceImage:
          endWord();
          current.push(createImage(piece.src, piece.text, piece.url));
          endWord();
        case PieceBreak:
          endWord();
          var lineBreak:Component = new Component();
          lineBreak.percentWidth = 100;
          lineBreak.height = 0;
          flow.addComponent(lineBreak);
      }
    }
    endWord();

    parent.addComponent(flow);
    return flow;
  }

  function flatten(inlines:Array<MarkdownInline>, classes:Array<String>, url:Null<String>, out:Array<Piece>):Void
  {
    for (item in inlines)
    {
      switch (item)
      {
        case Text(text):
          out.push({kind: PieceText, text: text, classes: classes, url: url, src: ''});
        case Bold(inner):
          flatten(inner, classes.concat(['md-bold']), url, out);
        case Italic(inner):
          flatten(inner, classes.concat(['md-italic']), url, out);
        case Strike(inner):
          flatten(inner, classes.concat(['md-strike']), url, out);
        case Code(text):
          out.push({kind: PieceCode, text: text, classes: classes.concat(['md-code']), url: url, src: ''});
        case Key(text):
          out.push({kind: PieceKey, text: text, classes: ['md-key'], url: url, src: ''});
        case Link(target, inner):
          flatten(inner, classes.concat(['md-link']), target, out);
        case Image(src, alt, _):
          out.push({kind: PieceImage, text: alt, classes: classes, url: url, src: src});
        case LineBreak:
          out.push({kind: PieceBreak, text: '', classes: classes, url: url, src: ''});
      }
    }
  }

  function createSegment(text:String, piece:Piece, group:Null<Array<Component>>):Component
  {
    // Inconsolata has no italic face, so italic text is slanted when drawn.
    var label:Label = piece.classes.contains('md-italic') ? new MarkdownItalicLabel() : new Label();
    label.text = text;
    label.wordWrap = false;
    label.addClasses(piece.classes);
    if (piece.url != null)
    {
      var url:String = piece.url;
      label.onClick = _ -> clickLink(url);
    }
    if (group != null)
    {
      var members:Array<Component> = group;
      label.registerEvent(MouseEvent.MOUSE_OVER, _ -> for (c in members) c.addClass('md-link-hover'));
      label.registerEvent(MouseEvent.MOUSE_OUT, _ -> for (c in members) c.removeClass('md-link-hover'));
    }
    return label;
  }

  function createImage(src:String, alt:String, url:Null<String>):Component
  {
    var resource:Null<String> = resolveImage(src);
    if (resource == null)
    {
      var missing:Label = new Label();
      missing.text = '[Missing image: $src]';
      missing.addClass('md-missing');
      return missing;
    }

    var image:Image = new Image();
    image.addClass('md-image');
    image.registerEvent(UIEvent.CHANGE, _ -> fitImage(image));
    image.resource = resource;
    if (url != null)
    {
      var target:String = url;
      image.onClick = _ -> clickLink(target);
    }
    images.push(image);
    return image;
  }

  function resolveImage(src:String):Null<String>
  {
    if (src.indexOf('://') != -1 || src.indexOf(':') != -1) return null;
    var relative:Null<String> = src.startsWith('/') ? normalizePath(src.substr(1)) : normalizePath(Path.join([MARKDOWN_ROOT, pageDirectory(), src]));
    if (relative == null) return null;
    var ext:String = Path.extension(relative);
    var asset:AssetPath = Paths.file(Path.withoutExtension(relative), ext == '' ? 'png' : ext, false);
    return asset.exists() ? asset.toString() : null;
  }

  function fitImages():Void
  {
    for (image in images)
      fitImage(image);
  }

  /**
   * Shrink an image to the space it has, keeping its aspect ratio.
   */
  function fitImage(image:Image):Void
  {
    var parent:Null<Component> = image.parentComponent;
    if (parent == null || image.originalWidth <= 0 || image.originalHeight <= 0) return;
    var available:Float = parent.width - parent.layout.paddingLeft - parent.layout.paddingRight;
    // Side images leave most of the row for the text next to them.
    if (image.hasClass('md-image-side')) available *= SIDE_IMAGE_WIDTH;
    var maxHeight:Float = scroll.height * MAX_IMAGE_HEIGHT;
    var scale:Float = 1;
    if (available > 0) scale = Math.min(scale, available / image.originalWidth);
    if (maxHeight > 0) scale = Math.min(scale, maxHeight / image.originalHeight);
    var w:Float = Math.ffloor(image.originalWidth * scale);
    var h:Float = Math.ffloor(image.originalHeight * scale);
    if (image.width != w || image.height != h)
    {
      image.width = w;
      image.height = h;
    }
  }

  function pageDirectory():String
  {
    return currentPage == null ? '' : Path.directory(currentPage);
  }

  static function normalizePage(id:String):String
  {
    id = id.trim();
    while (id.startsWith('/'))
      id = id.substr(1);
    if (id.toLowerCase().endsWith('.md')) id = id.substr(0, id.length - 3);
    return id;
  }

  /**
   * Resolve `.` and `..` segments. Returns null if the path climbs above its root.
   */
  static function normalizePath(path:String):Null<String>
  {
    var out:Array<String> = [];
    for (part in path.replace('\\', '/').split('/'))
    {
      if (part == '' || part == '.') continue;
      if (part == '..')
      {
        if (out.length == 0) return null;
        out.pop();
      }
      else
      {
        out.push(part);
      }
    }
    return out.join('/');
  }

  static function isPlain(inlines:Array<MarkdownInline>):Bool
  {
    for (item in inlines)
    {
      switch (item)
      {
        case Text(_) | LineBreak:
        default:
          return false;
      }
    }
    return true;
  }

  static function plainLines(inlines:Array<MarkdownInline>):String
  {
    var out:StringBuf = new StringBuf();
    for (item in inlines)
    {
      switch (item)
      {
        case Text(text):
          out.add(text);
        case LineBreak:
          out.add('\n');
        default:
      }
    }
    return out.toString();
  }
}

private typedef CachedPage =
{
  content:VBox,
  anchors:Map<String, Component>,
  images:Array<Image>
}

private enum PieceKind
{
  PieceText;
  PieceCode;
  PieceKey;
  PieceImage;
  PieceBreak;
}

private typedef Piece =
{
  kind:PieceKind,
  text:String,
  classes:Array<String>,
  url:Null<String>,
  src:String
}

@:dox(hide)
@:noCompletion
private class PageBehaviour extends DataBehaviour
{
  override function validateData():Void
  {
    if (_value == null || _value.isNull) return;
    var view:MarkdownView = cast _component;
    view.showPage(_value.toString());
  }
}
