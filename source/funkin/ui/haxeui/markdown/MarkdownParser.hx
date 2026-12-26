package funkin.ui.haxeui.markdown;

using StringTools;

/**
 * A block level markdown element.
 */
enum MarkdownBlock
{
  Heading(level:Int, content:Array<MarkdownInline>, anchor:String);
  Paragraph(content:Array<MarkdownInline>);
  BlockQuote(blocks:Array<MarkdownBlock>);
  Callout(kind:String, blocks:Array<MarkdownBlock>);
  ListBlock(ordered:Bool, start:Int, items:Array<MarkdownListItem>);
  CodeBlock(language:String, code:String);
  Table(header:Array<Array<MarkdownInline>>, alignments:Array<String>, rows:Array<Array<Array<MarkdownInline>>>);
  Rule;
}

/**
 * A list item in a markdown list.
 */
typedef MarkdownListItem =
{
  checked:Null<Bool>,
  blocks:Array<MarkdownBlock>
}

/**
 * An inline markdown element.
 */
enum MarkdownInline
{
  Text(text:String);
  Bold(content:Array<MarkdownInline>);
  Italic(content:Array<MarkdownInline>);
  Strike(content:Array<MarkdownInline>);
  Code(text:String);
  Key(text:String);
  Link(url:String, content:Array<MarkdownInline>);
  Image(src:String, alt:String, title:String);
  LineBreak;
}

/**
 * A markdown parser that produces a tree of blocks and inlines.
 */
class MarkdownParser
{
  static final HEADING:EReg = ~/^ {0,3}(#{1,6})(?:[ \t]+(.*?))?(?:[ \t]+#+)?[ \t]*$/;
  static final FENCE:EReg = ~/^( {0,3})(`{3,}|~{3,})[ \t]*([^`\s]*)/;
  static final RULE:EReg = ~/^ {0,3}([-*_])([ \t]*\1){2,}[ \t]*$/;
  static final SETEXT:EReg = ~/^ {0,3}(=+|-+)[ \t]*$/;
  static final LIST_ITEM:EReg = ~/^( {0,3})([-*+]|[0-9]{1,9}[.)])([ \t]+|$)(.*)$/;
  static final TASK:EReg = ~/^\[([ xX])\][ \t]+/;
  static final TABLE_SEPARATOR:EReg = ~/^ {0,3}\|?[ \t]*:?-+:?[ \t]*(\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*$/;
  static final CALLOUT:EReg = ~/^\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\][ \t]*$/i;
  static final HTML_COMMENT:EReg = ~/<!--[\s\S]*?-->/g;
  static final PUNCTUATION:String = '!"#$%&\'()*+,-./:;<=>?@[\\]^_`{|}~';

  var anchors:Map<String, Int> = [];

  public function new() {}

  /**
   * Parse a markdown document.
   * @param text The markdown source.
   * @return The blocks of the document.
   */
  public static function parse(text:String):Array<MarkdownBlock>
  {
    return new MarkdownParser().parseDocument(text);
  }

  /**
   * Github slug.
   * @param text The plain heading text.
   * @return The anchor, without the leading `#`.
   */
  public static function slugify(text:String):String
  {
    var out:StringBuf = new StringBuf();
    for (i in 0...text.length)
    {
      var c:String = text.charAt(i).toLowerCase();
      if (c == ' ') out.add('-');
      else if (c == '-' || c == '_' || isAlphaNumeric(c)) out.add(c);
    }
    return out.toString();
  }

  /**
   * Flatten inline elements into plain text.
   * @param content The inlines to flatten.
   * @return The text without any formatting.
   */
  public static function plainText(content:Array<MarkdownInline>):String
  {
    var out:StringBuf = new StringBuf();
    for (item in content)
    {
      switch (item)
      {
        case Text(text) | Code(text) | Key(text):
          out.add(text);
        case Bold(inner) | Italic(inner) | Strike(inner) | Link(_, inner):
          out.add(plainText(inner));
        case Image(_, alt, _):
          out.add(alt);
        case LineBreak:
          out.add(' ');
      }
    }
    return out.toString();
  }

  public function parseDocument(text:String):Array<MarkdownBlock>
  {
    anchors.clear();
    text = text.replace('\r\n', '\n').replace('\r', '\n').replace('\t', '    ');
    if (text.charCodeAt(0) == 0xFEFF) text = text.substr(1);
    text = HTML_COMMENT.replace(text, '');
    return parseBlocks(text.split('\n'));
  }

  function parseBlocks(lines:Array<String>):Array<MarkdownBlock>
  {
    var blocks:Array<MarkdownBlock> = [];
    var i:Int = 0;
    while (i < lines.length)
    {
      var line:String = lines[i];
      if (isBlank(line))
      {
        i++;
        continue;
      }

      if (FENCE.match(line))
      {
        var indent:Int = FENCE.matched(1).length;
        var marker:String = FENCE.matched(2);
        var language:String = FENCE.matched(3);
        var code:Array<String> = [];
        i++;
        while (i < lines.length && !isFenceClose(lines[i], marker))
        {
          code.push(stripIndent(lines[i], indent));
          i++;
        }
        i++;
        blocks.push(CodeBlock(language, code.join('\n')));
        continue;
      }

      if (HEADING.match(line))
      {
        var level:Int = HEADING.matched(1).length;
        var content:String = HEADING.matched(2) ?? '';
        blocks.push(makeHeading(level, content.trim()));
        i++;
        continue;
      }

      if (RULE.match(line))
      {
        blocks.push(Rule);
        i++;
        continue;
      }

      if (isQuote(line))
      {
        var inner:Array<String> = [];
        while (i < lines.length && !isBlank(lines[i]))
        {
          inner.push(stripQuote(lines[i]));
          i++;
        }
        if (inner.length > 0 && CALLOUT.match(inner[0].trim()))
        {
          blocks.push(Callout(CALLOUT.matched(1).toLowerCase(), parseBlocks(inner.slice(1))));
        }
        else
        {
          blocks.push(BlockQuote(parseBlocks(inner)));
        }
        continue;
      }

      if (LIST_ITEM.match(line))
      {
        i = parseList(lines, i, blocks);
        continue;
      }

      if (i + 1 < lines.length && line.indexOf('|') != -1 && TABLE_SEPARATOR.match(lines[i + 1]))
      {
        var header:Array<String> = splitRow(line);
        var separator:Array<String> = splitRow(lines[i + 1]);
        if (header.length == separator.length)
        {
          var alignments:Array<String> = [for (cell in separator) cellAlignment(cell)];
          var rows:Array<Array<Array<MarkdownInline>>> = [];
          i += 2;
          while (i < lines.length && !isBlank(lines[i]) && lines[i].indexOf('|') != -1)
          {
            var cells:Array<String> = splitRow(lines[i]);
            rows.push([for (c in 0...header.length) parseInline(cells[c] ?? '')]);
            i++;
          }
          blocks.push(Table([for (cell in header) parseInline(cell)], alignments, rows));
          continue;
        }
      }

      if (line.startsWith('    '))
      {
        var code:Array<String> = [];
        while (i < lines.length && (isBlank(lines[i]) || lines[i].startsWith('    ')))
        {
          code.push(lines[i].length >= 4 ? lines[i].substr(4) : '');
          i++;
        }
        while (code.length > 0 && isBlank(code[code.length - 1]))
          code.pop();
        blocks.push(CodeBlock('', code.join('\n')));
        continue;
      }

      var paragraph:Array<String> = [line.ltrim()];
      var setextLevel:Int = 0;
      i++;
      while (i < lines.length)
      {
        var next:String = lines[i];
        if (isBlank(next)) break;
        if (SETEXT.match(next))
        {
          setextLevel = SETEXT.matched(1).charAt(0) == '=' ? 1 : 2;
          i++;
          break;
        }
        if (startsBlock(next)) break;
        paragraph.push(next.ltrim());
        i++;
      }

      var text:String = paragraph.join('\n');
      if (setextLevel > 0) blocks.push(makeHeading(setextLevel, text.trim()));
      else
        blocks.push(Paragraph(parseInline(text.rtrim())));
    }
    return blocks;
  }

  function parseList(lines:Array<String>, i:Int, blocks:Array<MarkdownBlock>):Int
  {
    LIST_ITEM.match(lines[i]);
    var firstMarker:String = LIST_ITEM.matched(2);
    var ordered:Bool = isOrdered(firstMarker);
    var start:Int = ordered ? (Std.parseInt(firstMarker.substr(0, firstMarker.length - 1)) ?? 1) : 1;
    var kind:String = firstMarker.charAt(firstMarker.length - 1);
    var items:Array<MarkdownListItem> = [];

    while (i < lines.length)
    {
      if (!LIST_ITEM.match(lines[i])) break;
      var marker:String = LIST_ITEM.matched(2);
      if (isOrdered(marker) != ordered || marker.charAt(marker.length - 1) != kind) break;

      var baseIndent:Int = LIST_ITEM.matched(1).length;
      var gap:Int = LIST_ITEM.matched(3).length;
      var first:String = LIST_ITEM.matched(4);
      var contentIndent:Int = baseIndent + marker.length + ((gap == 0 || gap > 4) ? 1 : gap);

      var checked:Null<Bool> = null;
      if (TASK.match(first))
      {
        checked = TASK.matched(1) != ' ';
        first = TASK.matchedRight();
      }

      var itemLines:Array<String> = [first];
      i++;
      while (i < lines.length)
      {
        var next:String = lines[i];
        if (isBlank(next))
        {
          var j:Int = i + 1;
          while (j < lines.length && isBlank(lines[j]))
            j++;
          if (j < lines.length && indentOf(lines[j]) >= contentIndent)
          {
            for (_ in i...j)
              itemLines.push('');
            i = j;
            continue;
          }
          break;
        }
        var indent:Int = indentOf(next);
        if (indent > baseIndent)
        {
          itemLines.push(next.substr(Std.int(Math.min(indent, contentIndent))));
          i++;
          continue;
        }
        if (LIST_ITEM.match(next) || startsBlock(next)) break;
        itemLines.push(next.ltrim());
        i++;
      }
      items.push({checked: checked, blocks: parseBlocks(itemLines)});

      // Blank lines between items do not end the list.
      var k:Int = i;
      while (k < lines.length && isBlank(lines[k]))
        k++;
      if (k < lines.length && LIST_ITEM.match(lines[k])) i = k;
    }

    blocks.push(ListBlock(ordered, start, items));
    return i;
  }

  /**
   * Parse inline elements.
   * @param text The text of a paragraph, heading or table cell.
   * @return The inline elements.
   */
  public function parseInline(text:String):Array<MarkdownInline>
  {
    var out:Array<MarkdownInline> = [];
    var buf:StringBuf = new StringBuf();

    function flush():Void
    {
      var s:String = buf.toString();
      if (s.length == 0) return;
      buf = new StringBuf();
      if (out.length > 0)
      {
        switch (out[out.length - 1])
        {
          case Text(prev):
            out[out.length - 1] = Text(prev + s);
            return;
          default:
        }
      }
      out.push(Text(s));
    }

    var i:Int = 0;
    while (i < text.length)
    {
      var c:String = text.charAt(i);

      if (c == '\\' && i + 1 < text.length)
      {
        var n:String = text.charAt(i + 1);
        if (n == '\n')
        {
          flush();
          out.push(LineBreak);
          i += 2;
          continue;
        }
        if (PUNCTUATION.indexOf(n) != -1)
        {
          buf.add(n);
          i += 2;
          continue;
        }
      }

      if (c == '\n')
      {
        var s:String = buf.toString();
        buf = new StringBuf();
        buf.add(s.rtrim());
        if (s.endsWith('  '))
        {
          flush();
          out.push(LineBreak);
        }
        else
        {
          buf.add(' ');
        }
        i++;
        continue;
      }

      if (c == '`')
      {
        var run:Int = countRun(text, i, '`');
        var ticks:String = text.substr(i, run);
        var close:Int = text.indexOf(ticks, i + run);
        while (close != -1 && countRun(text, close, '`') != run)
          close = text.indexOf(ticks, close + countRun(text, close, '`'));
        if (close != -1)
        {
          var code:String = text.substring(i + run, close).replace('\n', ' ');
          if (code.length > 2 && code.startsWith(' ') && code.endsWith(' ')) code = code.substr(1, code.length - 2);
          flush();
          out.push(Code(code));
          i = close + run;
          continue;
        }
        buf.add(ticks);
        i += run;
        continue;
      }

      if (c == '*' || c == '_' || c == '~')
      {
        var run:Int = countRun(text, i, c);
        var intraword:Bool = c == '_' && i > 0 && isAlphaNumeric(text.charAt(i - 1));
        var handled:Bool = false;
        if (!intraword)
        {
          var sizes:Array<Int> = c == '~' ? [2] : [3, 2, 1];
          for (size in sizes)
          {
            if (run < size) continue;
            var close:Int = findCloser(text, c, size, i + size);
            if (close == -1) continue;
            var inner:Array<MarkdownInline> = parseInline(text.substring(i + size, close));
            flush();
            out.push(switch (size)
            {
              case 3: Bold([Italic(inner)]);
              case 2: c == '~' ? Strike(inner) : Bold(inner);
              default: Italic(inner);
            });
            i = close + size;
            handled = true;
            break;
          }
        }
        if (handled) continue;
        buf.add(text.substr(i, run));
        i += run;
        continue;
      }

      if (c == '!' && text.charAt(i + 1) == '[')
      {
        var link:Null<LinkMatch> = matchLink(text, i + 1);
        if (link != null)
        {
          flush();
          out.push(Image(link.url, plainText(parseInline(link.label)), link.title));
          i = link.end;
          continue;
        }
      }

      if (c == '[')
      {
        var link:Null<LinkMatch> = matchLink(text, i);
        if (link != null)
        {
          flush();
          out.push(Link(link.url, parseInline(link.label)));
          i = link.end;
          continue;
        }
      }

      if (c == '<')
      {
        var close:Int = text.indexOf('>', i);
        if (close != -1)
        {
          var tag:String = text.substring(i + 1, close);
          var lower:String = tag.toLowerCase().replace(' ', '');
          if (lower == 'br' || lower == 'br/')
          {
            flush();
            out.push(LineBreak);
            i = close + 1;
            continue;
          }
          if (lower == 'kbd')
          {
            var end:Int = text.toLowerCase().indexOf('</kbd>', close);
            if (end != -1)
            {
              flush();
              out.push(Key(text.substring(close + 1, end)));
              i = end + 6;
              continue;
            }
          }
          if ((tag.startsWith('http://') || tag.startsWith('https://')) && tag.indexOf(' ') == -1)
          {
            flush();
            out.push(Link(tag, [Text(tag)]));
            i = close + 1;
            continue;
          }
        }
      }

      if (c == 'h' && (i == 0 || !isAlphaNumeric(text.charAt(i - 1))) && (text.substr(i, 7) == 'http://' || text.substr(i, 8) == 'https://'))
      {
        var end:Int = i;
        while (end < text.length && !isWhitespace(text.charAt(end)) && text.charAt(end) != '<')
          end++;
        while (end > i && '.,;:!?)\'"'.indexOf(text.charAt(end - 1)) != -1)
          end--;
        var url:String = text.substring(i, end);
        flush();
        out.push(Link(url, [Text(url)]));
        i = end;
        continue;
      }

      buf.add(c);
      i++;
    }

    flush();
    return out;
  }

  function makeHeading(level:Int, text:String):MarkdownBlock
  {
    var content:Array<MarkdownInline> = parseInline(text);
    var anchor:String = slugify(plainText(content));
    var count:Int = anchors.get(anchor) ?? 0;
    anchors.set(anchor, count + 1);
    if (count > 0) anchor += '-$count';
    return Heading(level, content, anchor);
  }

  /**
   * Match `[label](url "title")` starting at the `[`.
   */
  function matchLink(text:String, start:Int):Null<LinkMatch>
  {
    var depth:Int = 0;
    var i:Int = start;
    var labelEnd:Int = -1;
    while (i < text.length)
    {
      var c:String = text.charAt(i);
      if (c == '\\') i++;
      else if (c == '[') depth++;
      else if (c == ']')
      {
        depth--;
        if (depth == 0)
        {
          labelEnd = i;
          break;
        }
      }
      i++;
    }
    if (labelEnd == -1 || text.charAt(labelEnd + 1) != '(') return null;

    depth = 0;
    i = labelEnd + 1;
    var urlEnd:Int = -1;
    while (i < text.length)
    {
      var c:String = text.charAt(i);
      if (c == '\\') i++;
      else if (c == '(') depth++;
      else if (c == ')')
      {
        depth--;
        if (depth == 0)
        {
          urlEnd = i;
          break;
        }
      }
      i++;
    }
    if (urlEnd == -1) return null;

    var url:String = text.substring(labelEnd + 2, urlEnd).trim();
    var title:String = '';
    var space:Int = url.indexOf(' ');
    if (space != -1 && !url.startsWith('<'))
    {
      title = url.substr(space + 1).trim();
      url = url.substr(0, space);
    }
    // `"title"`, `'title'` or `(title)`.
    if (title.length >= 2 && '"\'('.indexOf(title.charAt(0)) != -1) title = title.substr(1, title.length - 2);
    if (url.startsWith('<'))
    {
      var close:Int = url.indexOf('>');
      url = url.substring(1, close == -1 ? url.length : close);
    }
    return {label: text.substring(start + 1, labelEnd), url: url, title: title, end: urlEnd + 1};
  }

  /**
   * Find the next closer for a formatting run, such as `**` or `__`.
   */
  function findCloser(text:String, c:String, size:Int, from:Int):Int
  {
    if (from >= text.length || isWhitespace(text.charAt(from))) return -1;
    var i:Int = from;
    while (i < text.length)
    {
      var ch:String = text.charAt(i);
      if (ch == '\\')
      {
        i += 2;
        continue;
      }
      if (ch == '`')
      {
        var run:Int = countRun(text, i, '`');
        var close:Int = text.indexOf(text.substr(i, run), i + run);
        i = close == -1 ? i + run : close + run;
        continue;
      }
      if (ch == c)
      {
        var run:Int = countRun(text, i, c);
        var after:String = text.charAt(i + run);
        var closes:Bool = i > from && !isWhitespace(text.charAt(i - 1)) && (c != '_' || !isAlphaNumeric(after));
        if (closes && (run == size || run == 3)) return i + run - size;
        i += run;
        continue;
      }
      i++;
    }
    return -1;
  }

  function startsBlock(line:String):Bool
  {
    if (HEADING.match(line) || FENCE.match(line) || RULE.match(line) || isQuote(line)) return true;
    if (LIST_ITEM.match(line) && LIST_ITEM.matched(4).trim().length > 0)
    {
      var marker:String = LIST_ITEM.matched(2);
      return !isOrdered(marker) || marker.startsWith('1');
    }
    return false;
  }

  static function splitRow(line:String):Array<String>
  {
    var s:String = line.trim();
    if (s.startsWith('|')) s = s.substr(1);
    if (s.endsWith('|') && !s.endsWith('\\|')) s = s.substr(0, s.length - 1);
    var cells:Array<String> = [];
    var buf:StringBuf = new StringBuf();
    var inCode:Bool = false;
    var i:Int = 0;
    while (i < s.length)
    {
      var c:String = s.charAt(i);
      if (c == '\\' && s.charAt(i + 1) == '|')
      {
        buf.add('|');
        i += 2;
        continue;
      }
      if (c == '`') inCode = !inCode;
      if (c == '|' && !inCode)
      {
        cells.push(buf.toString().trim());
        buf = new StringBuf();
      }
      else
      {
        buf.add(c);
      }
      i++;
    }
    cells.push(buf.toString().trim());
    return cells;
  }

  static function cellAlignment(cell:String):String
  {
    var left:Bool = cell.startsWith(':');
    var right:Bool = cell.endsWith(':');
    if (left && right) return 'center';
    if (right) return 'right';
    return 'left';
  }

  static function isFenceClose(line:String, marker:String):Bool
  {
    var s:String = line.trim();
    return s.startsWith(marker) && countRun(s, 0, marker.charAt(0)) == s.length && indentOf(line) < 4;
  }

  static function isQuote(line:String):Bool
  {
    return indentOf(line) < 4 && line.ltrim().startsWith('>');
  }

  static function stripQuote(line:String):String
  {
    var s:String = line.ltrim();
    if (!s.startsWith('>')) return s;
    s = s.substr(1);
    return s.startsWith(' ') ? s.substr(1) : s;
  }

  static function stripIndent(line:String, amount:Int):String
  {
    var n:Int = Std.int(Math.min(amount, indentOf(line)));
    return line.substr(n);
  }

  static function isOrdered(marker:String):Bool
  {
    var c:String = marker.charAt(marker.length - 1);
    return c == '.' || c == ')';
  }

  static function countRun(text:String, start:Int, c:String):Int
  {
    var n:Int = 0;
    while (start + n < text.length && text.charAt(start + n) == c)
      n++;
    return n;
  }

  static function indentOf(line:String):Int
  {
    var n:Int = 0;
    while (n < line.length && line.charAt(n) == ' ')
      n++;
    return n;
  }

  static inline function isBlank(line:String):Bool
  {
    return line.trim().length == 0;
  }

  static inline function isWhitespace(c:String):Bool
  {
    return c == '' || c == ' ' || c == '\n';
  }

  static function isAlphaNumeric(c:String):Bool
  {
    if (c.length == 0) return false;
    var code:Int = c.charCodeAt(0);
    return (code >= '0'.code && code <= '9'.code) || (code >= 'a'.code && code <= 'z'.code) || (code >= 'A'.code && code <= 'Z'.code) || code > 127;
  }
}

private typedef LinkMatch =
{
  label:String,
  url:String,
  title:String,
  end:Int
}
