"""MkDocs hook registering a Pygments lexer for Zynx source code blocks."""

from __future__ import annotations

__all__ = ["ZynxLexer"]

import pygments.lexers as _pyg_lexers
from pygments.lexer import RegexLexer, bygroups, words
from pygments.token import (
    Comment,
    Keyword,
    Name,
    Number,
    Operator,
    Punctuation,
    String,
    Whitespace,
)


class ZynxLexer(RegexLexer):
    """Pygments RegexLexer aligned with Zynx docs/grammar.md (43 reserved words)."""

    name = "Zynx"
    aliases = ["zynx", "zx"]
    filenames = ["*.zx", "*.zm"]
    mimetypes = ["text/x-zynx"]

    _KEYWORDS = (
        "import",
        "fn",
        "struct",
        "enum",
        "match",
        "defer",
        "return",
        "if",
        "else",
        "loop",
        "while",
        "for",
        "goto",
        "break",
        "continue",
        "val",
        "as",
        "sizeof",
        "class",
        "interface",
        "pub",
        "private",
        "protected",
        "virtual",
        "override",
        "static",
        "this",
        "super",
        "new",
        "delete",
        "is",
        "link",
        "try",
    )

    _CONSTANTS = ("true", "false", "null")

    _TYPES = (
        "int",
        "u8",
        "float",
        "bool",
        "str",
        "void",
        "any",
        "i8",
        "i16",
        "i32",
        "i64",
        "u16",
        "u32",
        "u64",
        "f32",
        "f64",
        "Fn",
    )

    _CONTEXTUAL = ("where", "async", "await")

    _PRELUDE = (
        "Option",
        "Result",
        "Some",
        "None",
        "Ok",
        "Err",
        "String",
        "StringBuilder",
        "Vec",
        "Deque",
        "RingBuf",
        "HashMap",
        "BitSet",
        "Arena",
        "Rc",
        "Arc",
        "Weak",
        "ArcWeak",
        "Poll",
        "Waker",
        "Reactor",
        "Channel",
        "Poller",
        "Matrix",
        "Complex",
    )

    tokens = {
        "root": [
            (r"\s+", Whitespace),
            (r"//[^\n]*", Comment.Single),
            (r"/\*", Comment.Multiline, "comment"),
            (r"@[A-Za-z_][A-Za-z0-9_]*", Name.Decorator),
            (
                r"\b(fn)(\s+)([A-Za-z_][A-Za-z0-9_]*)",
                bygroups(Keyword.Reserved, Whitespace, Name.Function),
            ),
            (
                r"\b(struct|enum|class|interface)(\s+)([A-Za-z_][A-Za-z0-9_]*)",
                bygroups(Keyword.Reserved, Whitespace, Name.Class),
            ),
            (words(_KEYWORDS, suffix=r"\b"), Keyword.Reserved),
            (words(_CONTEXTUAL, suffix=r"\b"), Keyword.Pseudo),
            (words(_CONSTANTS, suffix=r"\b"), Keyword.Constant),
            (words(_TYPES, suffix=r"\b"), Keyword.Type),
            (words(_PRELUDE, suffix=r"\b"), Name.Builtin),
            (r"'(?:\\[\\'\x22nrt0]|\\x[0-9a-fA-F]{2}|[^\\'\n])'", String.Char),
            (r'"', String.Double, "string"),
            (r"0[xX][0-9a-fA-F_]+", Number.Hex),
            (r"0[bB][01_]+", Number.Bin),
            (r"0[oO][0-7_]+", Number.Oct),
            (r"\d[\d_]*\.\d[\d_]*(?:[eE][+-]?\d+)?", Number.Float),
            (r"\d[\d_]*[eE][+-]?\d+", Number.Float),
            (r"\d[\d_]*", Number.Integer),
            (
                r"<<=|>>=|\.\.\.|=>|::|!!|==|!=|<=|>=|&&|\|\||\+\+|--|<<|>>"
                r"|[+\-*/%&|^]="
                r"|[+\-*/%~&|^!<>=]",
                Operator,
            ),
            (r"[(){}\[\],;.:]", Punctuation),
            (r"~(?=[A-Za-z_])", Operator),
            (r"[A-Za-z_][A-Za-z0-9_]*", Name),
        ],
        "comment": [
            (r"[^*/]+", Comment.Multiline),
            (r"/\*", Comment.Multiline, "#push"),
            (r"\*/", Comment.Multiline, "#pop"),
            (r"[*/]", Comment.Multiline),
        ],
        "string": [
            (r'\\[\\"\'nrt0]', String.Escape),
            (r"\\x[0-9a-fA-F]{2}", String.Escape),
            (r"\{\{|\}\}|%%", String.Escape),
            (r"\{[A-Za-z_][A-Za-z0-9_]*(?:%[^}]*)?\}", String.Interpol),
            (r"\{(?:%[^}]*)?\}", String.Interpol),
            (r"%[-+0 #]*\d*(?:\.\d+)?[diuxXfFeEgGsScp]", String.Interpol),
            (r'"', String.Double, "#pop"),
            (r'[^\\"{}%]+', String.Double),
            (r"[\\{}%]", String.Double),
        ],
    }


def _register() -> None:
    _pyg_lexers._lexer_cache[ZynxLexer.name] = ZynxLexer
    _pyg_lexers._lexer_cache["ZynxLexer"] = ZynxLexer
    _pyg_lexers.LEXERS["ZynxLexer"] = (
        __name__,
        ZynxLexer.name,
        tuple(ZynxLexer.aliases),
        tuple(ZynxLexer.filenames),
        tuple(ZynxLexer.mimetypes),
    )


_register()


def on_config(config):
    _register()
    return config
