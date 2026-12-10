package funkin.ui.haxeui.markdown;

/**
 * The kind of a highlighted piece of code.
 */
enum abstract CodeTokenKind(String) to String
{
  var Keyword = 'keyword';
  var Control = 'control';
  var Constant = 'constant';
  var Variable = 'variable';
  var Property = 'property';
  var Bracket1 = 'bracket1';
  var Bracket2 = 'bracket2';
  var Bracket3 = 'bracket3';
  var TypeName = 'type';
  var FunctionName = 'function';
  var StringLiteral = 'string';
  var NumberLiteral = 'number';
  var Comment = 'comment';
  var Metadata = 'metadata';
  var Preprocessor = 'preprocessor';
}

/**
 * A highlighted range of code, `end` is exclusive.
 */
typedef CodeToken =
{
  kind:CodeTokenKind,
  start:Int,
  end:Int
}

/**
 * Markdown code syntax highlighter.
 */
class MarkdownHighlighter
{
  static final HAXE_KEYWORDS:Array<String> = [
    'abstract', 'break', 'case', 'cast', 'catch', 'class', 'continue', 'default', 'do', 'dynamic', 'else', 'enum', 'extends', 'extern', 'final',
    'for', 'function', 'if', 'implements', 'import', 'in', 'inline', 'interface', 'macro', 'new', 'operator', 'overload', 'override', 'package',
    'private', 'public', 'return', 'static', 'switch', 'throw', 'try', 'typedef', 'untyped', 'using', 'var', 'while'
  ];

  static final JS_KEYWORDS:Array<String> = [
    'async', 'await', 'break', 'case', 'catch', 'class', 'const', 'continue', 'default', 'delete', 'do', 'else', 'export', 'extends', 'for',
    'function', 'if', 'import', 'in', 'instanceof', 'let', 'new', 'of', 'return', 'static', 'switch', 'throw', 'try', 'typeof', 'var', 'while',
    'yield'
  ];

  static final CONSTANTS:Array<String> = ['true', 'false', 'null', 'this', 'super', 'undefined'];

  /**
   * Keywords VS Code colors as control flow (purple) instead of storage (blue).
   */
  static final CONTROL:Array<String> = [
    'await', 'break', 'case', 'catch', 'continue', 'default', 'do', 'else', 'export', 'for', 'from', 'if', 'import', 'in', 'of', 'package',
    'return', 'switch', 'throw', 'try', 'using', 'while', 'yield'
  ];

  /**
   * Bracket pair colors cycle through these by nesting depth, like VS Code.
   */
  static final BRACKETS:Array<CodeTokenKind> = [Bracket1, Bracket2, Bracket3];

  /**
   * @param language The fence language, such as `haxe`.
   * @return Whether the language gets highlighted.
   */
  public static function supports(language:String):Bool
  {
    return keywordsFor(language) != null;
  }

  /**
   * Split code into highlighted ranges.
   * @param code The code to highlight.
   * @param language The fence language, such as `haxe`.
   * @return The ranges, in order.
   */
  public static function highlight(code:String, language:String):Array<CodeToken>
  {
    var tokens:Array<CodeToken> = [];
    var keywords:Null<Array<String>> = keywordsFor(language);
    if (keywords == null) return tokens;
    var isHaxe:Bool = keywords == HAXE_KEYWORDS;
    var isJson:Bool = keywords.length == 0;
    var depth:Int = 0;

    var i:Int = 0;
    var length:Int = code.length;
    while (i < length)
    {
      var c:Int = code.charCodeAt(i);
      var next:Int = i + 1 < length ? code.charCodeAt(i + 1) : 0;

      if (c == '/'.code && next == '/'.code)
      {
        var end:Int = code.indexOf('\n', i);
        if (end == -1) end = length;
        tokens.push({kind: Comment, start: i, end: end});
        i = end;
        continue;
      }

      if (c == '/'.code && next == '*'.code)
      {
        var end:Int = code.indexOf('*/', i + 2);
        end = end == -1 ? length : end + 2;
        tokens.push({kind: Comment, start: i, end: end});
        i = end;
        continue;
      }

      if (c == '"'.code || c == "'".code || c == '`'.code)
      {
        var end:Int = i + 1;
        while (end < length && code.charCodeAt(end) != c)
        {
          if (code.charCodeAt(end) == '\\'.code) end++;
          end++;
        }
        end = end < length ? end + 1 : length;
        // JSON keys are colored like properties.
        var after:Int = end;
        while (after < length && code.charCodeAt(after) == ' '.code)
          after++;
        var isKey:Bool = isJson && after < length && code.charCodeAt(after) == ':'.code;
        tokens.push({kind: isKey ? Property : StringLiteral, start: i, end: end});
        i = end;
        continue;
      }

      if (isDigit(c) || (c == '.'.code && isDigit(next)))
      {
        var end:Int = i + 1;
        while (end < length && (isIdentifierChar(code.charCodeAt(end)) || code.charCodeAt(end) == '.'.code))
          end++;
        tokens.push({kind: NumberLiteral, start: i, end: end});
        i = end;
        continue;
      }

      if (isHaxe && c == '@'.code)
      {
        var end:Int = i + 1;
        if (end < length && code.charCodeAt(end) == ':'.code) end++;
        while (end < length && isIdentifierChar(code.charCodeAt(end)))
          end++;
        tokens.push({kind: Metadata, start: i, end: end});
        i = end;
        continue;
      }

      if (isHaxe && c == '#'.code && isIdentifierStart(next))
      {
        var end:Int = i + 1;
        while (end < length && isIdentifierChar(code.charCodeAt(end)))
          end++;
        tokens.push({kind: Preprocessor, start: i, end: end});
        i = end;
        continue;
      }

      if (isIdentifierStart(c))
      {
        var end:Int = i + 1;
        while (end < length && isIdentifierChar(code.charCodeAt(end)))
          end++;
        var word:String = code.substring(i, end);
        var after:Int = end;
        while (after < length && code.charCodeAt(after) == ' '.code)
          after++;
        var kind:CodeTokenKind = Variable;
        if (keywords.contains(word)) kind = CONTROL.contains(word) ? Control : Keyword;
        else if (CONSTANTS.contains(word)) kind = Constant;
        else if (after < length && code.charCodeAt(after) == '('.code) kind = FunctionName;
        else if (c >= 'A'.code && c <= 'Z'.code) kind = TypeName;
        tokens.push({kind: kind, start: i, end: end});
        i = end;
        continue;
      }

      if (c == '('.code || c == '['.code || c == '{'.code)
      {
        tokens.push({kind: BRACKETS[depth % BRACKETS.length], start: i, end: i + 1});
        depth++;
      }
      else if (c == ')'.code || c == ']'.code || c == '}'.code)
      {
        if (depth > 0) depth--;
        tokens.push({kind: BRACKETS[depth % BRACKETS.length], start: i, end: i + 1});
      }

      i++;
    }
    return tokens;
  }

  static function keywordsFor(language:String):Null<Array<String>>
  {
    return switch (language.toLowerCase())
    {
      case 'haxe' | 'hx' | 'hxc' | 'hscript' | 'hxs': HAXE_KEYWORDS;
      case 'js' | 'javascript' | 'ts' | 'typescript': JS_KEYWORDS;
      case 'json': [];
      default: null;
    }
  }

  static inline function isDigit(c:Int):Bool
  {
    return c >= '0'.code && c <= '9'.code;
  }

  static inline function isIdentifierStart(c:Int):Bool
  {
    return (c >= 'a'.code && c <= 'z'.code) || (c >= 'A'.code && c <= 'Z'.code) || c == '_'.code;
  }

  static inline function isIdentifierChar(c:Int):Bool
  {
    return isIdentifierStart(c) || isDigit(c);
  }
}
