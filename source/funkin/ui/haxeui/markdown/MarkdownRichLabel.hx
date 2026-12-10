package funkin.ui.haxeui.markdown;

import flixel.text.FlxText.FlxTextFormat;
import flixel.util.FlxColor;
import funkin.ui.haxeui.markdown.MarkdownParser.MarkdownInline;
import haxe.ui.Toolkit;
import haxe.ui.components.Label;
import haxe.ui.events.MouseEvent;

/**
 * A styled range of a rich label's text, `end` is exclusive.
 */
typedef RichSpan =
{
  start:Int,
  end:Int,
  bold:Bool,
  code:Bool,
  strike:Bool,
  link:Int
}

/**
 * One wrapping label for a paragraph with bold, code, strikethrough and links.
 */
class MarkdownRichLabel extends Label
{
  static final LINK_COLOR:Int = 0xFF4FA3FF;
  static final LINK_HOVER_COLOR:Int = 0xFF8CC4FF;
  static final CODE_COLOR:Int = 0xFFE6C07B;
  static final STRIKE_COLOR:Int = 0xFF888888;

  /**
   * Called with a link's target when it is clicked.
   */
  public var onLinkClicked:Null<String->Void> = null;

  var spans:Array<RichSpan> = [];
  var links:Array<String> = [];
  var builtText:String = '';
  var formattedText:Null<String> = null;
  var hoveredLink:Int = -1;

  public function new()
  {
    super();
  }

  /**
   * @param inlines The inlines to show.
   * @return Whether a rich label can show all of them.
   */
  public static function canShow(inlines:Array<MarkdownInline>):Bool
  {
    for (item in inlines)
    {
      switch (item)
      {
        case Key(_) | Italic(_) | Image(_, _, _):
          return false;
        case Bold(inner) | Strike(inner) | Link(_, inner):
          if (!canShow(inner)) return false;
        default:
      }
    }
    return true;
  }

  /**
   * Set the text and styles from inline elements.
   * @param inlines The inlines to show, which `canShow` must accept.
   */
  public function setInlines(inlines:Array<MarkdownInline>):Void
  {
    var buf:StringBuf = new StringBuf();
    spans = [];
    links = [];
    var length:Int = 0;

    function walk(items:Array<MarkdownInline>, bold:Bool, strike:Bool, link:Int):Void
    {
      for (item in items)
      {
        switch (item)
        {
          case Text(text):
            if (bold || strike || link >= 0) spans.push({start: length, end: length + text.length, bold: bold, code: false, strike: strike, link: link});
            buf.add(text);
            length += text.length;
          case Code(text):
            spans.push({start: length, end: length + text.length, bold: bold, code: true, strike: strike, link: link});
            buf.add(text);
            length += text.length;
          case Bold(inner):
            walk(inner, true, strike, link);
          case Strike(inner):
            walk(inner, bold, true, link);
          case Link(url, inner):
            links.push(url);
            walk(inner, bold, strike, links.length - 1);
          case LineBreak:
            buf.add('\n');
            length++;
          default:
        }
      }
    }
    walk(inlines, false, false, -1);

    builtText = buf.toString();
    formattedText = null;
    text = builtText;

    if (links.length > 0)
    {
      registerEvent(MouseEvent.MOUSE_MOVE, onMouseMove);
      registerEvent(MouseEvent.MOUSE_OUT, _ -> setHoveredLink(-1));
      registerEvent(MouseEvent.CLICK, onMouseClick);
    }
  }

  override function validateComponentInternal(nextFrame:Bool = true):Void
  {
    super.validateComponentInternal(nextFrame);
    if (!hasTextDisplay()) return;

    var tf = getTextDisplay().tf;
    if (tf.text == formattedText) return;
    formattedText = tf.text;
    applyFormats();
  }

  function applyFormats():Void
  {
    var tf = getTextDisplay().tf;
    tf.clearFormats();
    if (tf.text != builtText) return;
    for (span in spans)
    {
      var color:Null<Int> = null;
      if (span.link >= 0) color = span.link == hoveredLink ? LINK_HOVER_COLOR : LINK_COLOR;
      else if (span.code) color = CODE_COLOR;
      else if (span.strike) color = STRIKE_COLOR;
      var fontColor:Null<FlxColor> = color == null ? null : (color : FlxColor);
      tf.addFormat(new FlxTextFormat(fontColor, span.bold ? true : null), span.start, span.end);
    }
  }

  function setHoveredLink(link:Int):Void
  {
    if (link == hoveredLink) return;
    hoveredLink = link;
    customStyle.cursor = link >= 0 ? 'pointer' : null;
    invalidateComponentStyle();
    if (hasTextDisplay()) applyFormats();
  }

  function onMouseMove(event:MouseEvent):Void
  {
    setHoveredLink(linkAt(event));
  }

  function onMouseClick(event:MouseEvent):Void
  {
    var link:Int = linkAt(event);
    if (link >= 0 && onLinkClicked != null) onLinkClicked(links[link]);
  }

  /**
   * Find the link under the mouse.
   * @return The link's index, or -1.
   */
  function linkAt(event:MouseEvent):Int
  {
    if (!hasTextDisplay() || event.localX == null || event.localY == null) return -1;
    var display = getTextDisplay();
    var tf = display.tf;
    if (tf.width <= 0) return -1;

    var resolution:Float = tf.frameWidth / tf.width;
    var x:Float = (event.localX - display.left) * Toolkit.scaleX * resolution;
    var y:Float = (event.localY - display.top) * Toolkit.scaleY * resolution;
    var index:Int = tf.textField.getCharIndexAtPoint(x, y);
    if (index < 0) return -1;

    for (span in spans)
    {
      if (span.link >= 0 && index >= span.start && index < span.end) return span.link;
    }
    return -1;
  }
}
