package funkin.ui.haxeui.markdown;

import flixel.text.FlxText.FlxTextFormat;
import funkin.ui.haxeui.markdown.MarkdownHighlighter;
import haxe.ui.components.Label;

/**
 * A label that highlights code fences in markdown.
 */
class MarkdownCodeLabel extends Label
{
  // VS Code Dark+ colors, with bracket pair colorization.
  static final COLORS:Map<String, Int> = [
    'keyword' => 0xFF569CD6,
    'control' => 0xFFC586C0,
    'constant' => 0xFF569CD6,
    'variable' => 0xFF9CDCFE,
    'property' => 0xFF9CDCFE,
    'type' => 0xFF4EC9B0,
    'function' => 0xFFDCDCAA,
    'string' => 0xFFCE9178,
    'number' => 0xFFB5CEA8,
    'comment' => 0xFF6A9955,
    'metadata' => 0xFF569CD6,
    'preprocessor' => 0xFFC586C0,
    'bracket1' => 0xFFFFD700,
    'bracket2' => 0xFFDA70D6,
    'bracket3' => 0xFF179FFF
  ];

  static final FORMATS:Map<String, FlxTextFormat> = [];

  /**
   * The fence language, such as `haxe`.
   */
  public var language:String = '';

  var formattedText:Null<String> = null;

  public function new()
  {
    super();
  }

  override function validateComponentInternal(nextFrame:Bool = true):Void
  {
    super.validateComponentInternal(nextFrame);
    if (!hasTextDisplay()) return;

    // Setting the text clears the formats, so they are added again whenever the text changes.
    var tf = getTextDisplay().tf;
    if (tf.text == formattedText) return;
    formattedText = tf.text;
    tf.clearFormats();
    for (token in MarkdownHighlighter.highlight(tf.text, language))
      tf.addFormat(getFormat(token.kind), token.start, token.end);
  }

  static function getFormat(kind:String):FlxTextFormat
  {
    var format:Null<FlxTextFormat> = FORMATS.get(kind);
    if (format == null)
    {
      format = new FlxTextFormat(COLORS.get(kind) ?? 0xFFD4D4D4);
      FORMATS.set(kind, format);
    }
    return format;
  }
}
