"""kbsrc_pas.py - tolerant Borland Pascal 7 declaration parser and layout engine for src/*.PAS.

Used by kbcheck_src.py. Parses units/programs into declarations (types, constants, typed constants, variables,
routines with parameters/directives, nested routines) and skips statement bodies. Computes SizeOf and field offsets
with the BP7 rules (records are never padded; sets, enums and subranges take the smallest integer/bitmap size).
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field

KEYWORDS = {
    'and', 'array', 'asm', 'begin', 'case', 'const', 'constructor', 'destructor', 'div', 'do', 'downto', 'else', 'end',
    'file', 'for', 'function', 'goto', 'if', 'implementation', 'in', 'inherited', 'inline', 'interface', 'label',
    'mod', 'nil', 'not', 'object', 'of', 'or', 'packed', 'procedure', 'program', 'record', 'repeat', 'set', 'shl',
    'shr', 'string', 'then', 'to', 'type', 'unit', 'until', 'uses', 'var', 'while', 'with', 'xor'}


@dataclass
class Tok:
    kind: str     # id num str sym eof
    val: str
    line: int

    def is_(self, *vals):
        return self.kind in ('id', 'sym') and self.val.lower() in vals


def lex(text: str):
    toks, i, n, line = [], 0, len(text), 1
    while i < n:
        c = text[i]
        if c == '\n':
            line += 1
            i += 1
        elif c in ' \t\r\x1a':
            i += 1
        elif c == '{':
            j = text.find('}', i)
            if j < 0:
                j = n - 1
            line += text.count('\n', i, j)
            i = j + 1
        elif text.startswith('(*', i):
            j = text.find('*)', i + 2)
            if j < 0:
                j = n - 2
            line += text.count('\n', i, j)
            i = j + 2
        elif text.startswith('//', i):
            j = text.find('\n', i)
            i = n if j < 0 else j
        elif c == "'":
            j = i + 1
            while True:
                k = text.find("'", j)
                if k < 0:
                    j = n
                    break
                if k + 1 < n and text[k + 1] == "'":
                    j = k + 2
                    continue
                j = k + 1
                break
            toks.append(Tok('str', text[i:j], line))
            i = j
        elif c == '#':
            m = re.compile(r'#(\$[0-9A-Fa-f]+|\d+)').match(text, i)
            toks.append(Tok('str', m.group(0) if m else '#', line))
            i = m.end() if m else i + 1
        elif c == '$':
            m = re.compile(r'\$[0-9A-Fa-f]+').match(text, i)
            toks.append(Tok('num', m.group(0), line))
            i = m.end()
        elif c.isdigit():
            m = re.compile(r'\d+(\.\d+)?([eE][+-]?\d+)?').match(text, i)
            s = m.group(0)
            if '.' in s and text.startswith('..', i + len(s.split('.')[0])):
                s = s.split('.')[0]
            toks.append(Tok('num', s, line))
            i += len(s)
        elif c.isalpha() or c == '_':
            m = re.compile(r'[A-Za-z_][A-Za-z0-9_]*').match(text, i)
            toks.append(Tok('id', m.group(0), line))
            i = m.end()
        else:
            two = text[i:i + 2]
            if two in ('..', ':=', '<=', '>=', '<>'):
                toks.append(Tok('sym', two, line))
                i += 2
            else:
                toks.append(Tok('sym', c, line))
                i += 1
    toks.append(Tok('eof', '', line))
    return toks


# ---------------------------------------------------------------- declarations
@dataclass
class Param:
    name: str
    mode: str          # '' value, 'var', 'const'
    type: object       # type AST or None (untyped var)


@dataclass
class Routine:
    kind: str          # procedure | function
    name: str
    unit: str
    line: int
    params: list
    result: object
    directives: list
    nested_in: str = ''
    has_body: bool = False
    in_interface: bool = False
    body_line: int = 0


@dataclass
class Var:
    name: str
    type: object
    unit: str
    line: int
    typed_const: bool = False
    absolute: bool = False
    private: bool = False
    scope: str = ''
    abs_of: str = ''


@dataclass
class UnitInfo:
    name: str
    path: str
    uses: list = field(default_factory=list)
    types: dict = field(default_factory=dict)       # lowername -> (name, ast, line, interface?)
    consts: dict = field(default_factory=dict)      # lowername -> (name, value, line)
    vars: list = field(default_factory=list)
    routines: list = field(default_factory=list)    # all, including nested
    is_program: bool = False
    init_line: int = 0


class Parser:
    def __init__(self, text, path):
        self.t = lex(text)
        self.p = 0
        self.path = path
        self.u = None
        self.iface = True

    # token helpers
    @property
    def cur(self):
        return self.t[self.p]

    def peek(self, k=1):
        return self.t[min(self.p + k, len(self.t) - 1)]

    def adv(self):
        t = self.t[self.p]
        self.p += 1
        return t

    def accept(self, *vals):
        if self.cur.is_(*vals):
            return self.adv()
        return None

    def expect(self, *vals):
        t = self.accept(*vals)
        if not t:
            raise SyntaxError(f'{self.path}:{self.cur.line}: expected {vals}, got {self.cur.val!r}')
        return t

    def ident(self):
        t = self.cur
        if t.kind != 'id':
            raise SyntaxError(f'{self.path}:{t.line}: expected identifier, got {t.val!r}')
        self.p += 1
        return t.val

    # --------------------------------------------------------------- unit
    def parse(self) -> UnitInfo:
        if self.accept('unit'):
            name = self.ident()
            self.expect(';')
            self.u = UnitInfo(name, self.path)
            self.expect('interface')
            self.iface = True
            self.sections()
            self.expect('implementation')
            self.iface = False
            self.sections()
            self.u.init_line = self.cur.line if self.cur.is_('begin') else 0
            if not self.cur.is_('begin', 'end'):
                raise SyntaxError(f'{self.path}:{self.cur.line}: unit body not reached, at {self.cur.val!r}')
        else:
            self.expect('program')
            name = self.ident()
            if self.accept('('):
                while not self.accept(')'):
                    self.adv()
            self.expect(';')
            self.u = UnitInfo(name, self.path, is_program=True)
            self.iface = False
            self.sections()
            self.u.init_line = self.cur.line if self.cur.is_('begin') else 0
        return self.u

    def sections(self):
        while True:
            c = self.cur
            if c.is_('uses'):
                self.adv()
                while True:
                    self.u.uses.append(self.ident())
                    if not self.accept(','):
                        break
                self.expect(';')
            elif c.is_('type'):
                self.adv()
                self.type_section()
            elif c.is_('const'):
                self.adv()
                self.const_section('')
            elif c.is_('var'):
                self.adv()
                self.var_section()
            elif c.is_('label'):
                while not self.accept(';'):
                    self.adv()
            elif c.is_('procedure', 'function', 'constructor', 'destructor'):
                self.routine('')
            else:
                return

    # --------------------------------------------------------------- types
    def type_section(self):
        while self.cur.kind == 'id' and not self.cur.is_(*KEYWORDS) and self.peek().is_('='):
            line = self.cur.line
            name = self.ident()
            self.expect('=')
            ast = self.type_expr()
            self.expect(';')
            self.u.types[name.lower()] = (name, ast, line, self.iface)

    def type_expr(self):
        packed = bool(self.accept('packed'))
        c = self.cur
        if c.is_('array'):
            self.adv()
            idx = []
            if self.accept('['):
                while True:
                    idx.append(self.type_expr())
                    if not self.accept(','):
                        break
                self.expect(']')
            self.expect('of')
            elem = self.type_expr()
            if not idx:
                return ('openarray', elem)
            return ('array', idx, elem)
        if c.is_('record'):
            self.adv()
            fields, variant = self.field_list()
            self.expect('end')
            return ('record', fields, variant)
        if c.is_('set'):
            self.adv()
            self.expect('of')
            return ('set', self.type_expr())
        if c.is_('file'):
            self.adv()
            if self.accept('of'):
                return ('file', self.type_expr())
            return ('file', None)
        if c.is_('^'):
            self.adv()
            return ('ptr', self.type_expr_ref())
        if c.is_('string'):
            self.adv()
            if self.accept('['):
                n = self.cexpr()
                self.expect(']')
                return ('string', n)
            return ('string', 255)
        if c.is_('procedure', 'function'):
            kind = self.adv().val.lower()
            params = self.params()
            res = None
            if kind == 'function':
                self.expect(':')
                res = self.type_expr_ref()
            dirs = []
            # 'of object' unsupported in BP7
            return ('proc', kind, params, res, dirs)
        if c.is_('('):
            self.adv()
            names = []
            while True:
                names.append(self.ident())
                if self.accept('='):
                    self.cexpr()
                if not self.accept(','):
                    break
            self.expect(')')
            return ('enum', names)
        # identifier or subrange
        if c.kind == 'id' and not self.peek().is_('..', '+', '-', '*', '(') and not c.is_('not'):
            name = self.ident()
            if self.accept('.'):
                name = name + '.' + self.ident()
            return ('ident', name)
        lo = self.cexpr_ast()
        self.expect('..')
        hi = self.cexpr_ast()
        return ('range', lo, hi)

    def type_expr_ref(self):
        name = self.ident()
        if self.accept('.'):
            name = name + '.' + self.ident()
        return ('ident', name)

    def field_list(self):
        fields, variant = [], None
        while True:
            c = self.cur
            if c.is_('end', ')'):
                break
            if c.is_('case'):
                self.adv()
                tag = None
                if self.peek().is_(':'):
                    tag = self.ident()
                    self.expect(':')
                ttype = self.type_expr_ref()
                self.expect('of')
                variants = []
                while not self.cur.is_('end', ')'):
                    while not self.cur.is_(':'):
                        self.adv()
                    self.expect(':')
                    self.expect('(')
                    f2, v2 = self.field_list()
                    self.expect(')')
                    variants.append((f2, v2))
                    self.accept(';')
                variant = (tag, ttype, variants)
                break
            names = [self.ident()]
            while self.accept(','):
                names.append(self.ident())
            self.expect(':')
            t = self.type_expr()
            line = self.t[self.p - 1].line
            for n in names:
                fields.append((n, t, line))
            if not self.accept(';'):
                break
        return fields, variant

    # --------------------------------------------------------------- expressions
    def cexpr_ast(self):
        """Constant expression as token list (balanced), up to a terminator at depth 0."""
        toks, depth = [], 0
        while True:
            c = self.cur
            if c.kind == 'eof':
                break
            if depth == 0 and (c.is_(';', ',', ']', '..', ')', '=', ':') or c.is_('of', 'end', 'do', 'then')):
                break
            if c.is_('(', '['):
                depth += 1
            elif c.is_(')', ']'):
                depth -= 1
            toks.append(self.adv())
        return ('expr', toks)

    def cexpr(self):
        return self.cexpr_ast()

    # --------------------------------------------------------------- consts and vars
    def const_section(self, scope):
        while self.cur.kind == 'id' and not self.cur.is_(*KEYWORDS):
            if not (self.peek().is_('=', ':')):
                break
            line = self.cur.line
            name = self.ident()
            if self.accept(':'):
                t = self.type_expr()
                self.expect('=')
                self.skip_init()
                self.expect(';')
                self.u.vars.append(Var(name, t, self.u.name, line, typed_const=True, private=not self.iface, scope=scope))
            else:
                self.expect('=')
                e = self.cexpr_ast()
                self.expect(';')
                self.u.consts[name.lower()] = (name, e, line)

    def skip_init(self):
        depth = 0
        while True:
            c = self.cur
            if c.kind == 'eof':
                return
            if c.is_('(', '['):
                depth += 1
            elif c.is_(')', ']'):
                depth -= 1
            elif depth == 0 and c.is_(';'):
                return
            self.adv()

    def var_section(self):
        while self.cur.kind == 'id' and not self.cur.is_(*KEYWORDS) and self.peek().is_(',', ':'):
            line = self.cur.line
            names = [self.ident()]
            while self.accept(','):
                names.append(self.ident())
            self.expect(':')
            t = self.type_expr()
            ab, target = False, ''
            if self.accept('absolute'):
                ab = True
                if self.cur.kind == 'id' and self.peek().is_(';'):
                    target = self.cur.val
                self.skip_init()
            self.expect(';')
            for n in names:
                self.u.vars.append(Var(n, t, self.u.name, line, absolute=ab, private=not self.iface, abs_of=target))

    # --------------------------------------------------------------- routines
    def params(self):
        out = []
        if not self.accept('('):
            return out
        if self.accept(')'):
            return out
        while True:
            mode = ''
            if self.cur.is_('var', 'const'):
                mode = self.adv().val.lower()
            names = [self.ident()]
            while self.accept(','):
                names.append(self.ident())
            t = None
            if self.accept(':'):
                t = self.type_expr()
            for n in names:
                out.append(Param(n, mode, t))
            if self.accept(';'):
                continue
            self.expect(')')
            break
        return out

    def routine(self, nested_in):
        kw = self.adv()
        kind = 'procedure' if kw.val.lower() in ('procedure', 'constructor', 'destructor') else 'function'
        name = self.ident()
        params = self.params()
        result = None
        if kind == 'function' and self.accept(':'):
            result = self.type_expr_ref()
        self.expect(';')
        dirs = []
        has_body = False
        while True:
            c = self.cur
            if c.is_('far', 'near', 'assembler', 'forward', 'interrupt', 'external'):
                dirs.append(self.adv().val.lower())
                if dirs[-1] == 'external':
                    while not self.cur.is_(';'):
                        self.adv()
                self.expect(';')
            elif c.is_('inline'):
                self.adv()
                depth = 0
                while True:
                    if self.cur.is_('('):
                        depth += 1
                    elif self.cur.is_(')'):
                        depth -= 1
                        if depth == 0:
                            self.adv()
                            break
                    self.adv()
                dirs.append('inline')
                self.expect(';')
            else:
                break
        r = Routine(kind, name, self.u.name, kw.line, params, result, dirs, nested_in, False, self.iface)
        self.u.routines.append(r)
        if self.iface or 'forward' in dirs or 'external' in dirs or 'inline' in dirs:
            return r
        # local declarations
        while True:
            c = self.cur
            if c.is_('const'):
                self.adv()
                self.const_section(name)
            elif c.is_('type'):
                self.adv()
                self.local_types()
            elif c.is_('var'):
                self.adv()
                self.local_vars()
            elif c.is_('label'):
                while not self.accept(';'):
                    self.adv()
            elif c.is_('procedure', 'function'):
                self.routine(name)
            else:
                break
        r.has_body = True
        r.body_line = self.cur.line
        self.skip_block()
        self.accept(';')
        return r

    def local_types(self):
        while self.cur.kind == 'id' and not self.cur.is_(*KEYWORDS) and self.peek().is_('='):
            self.ident()
            self.expect('=')
            self.type_expr()
            self.expect(';')

    def local_vars(self):
        while self.cur.kind == 'id' and not self.cur.is_(*KEYWORDS) and self.peek().is_(',', ':'):
            self.ident()
            while self.accept(','):
                self.ident()
            self.expect(':')
            self.type_expr()
            if self.accept('absolute'):
                self.skip_init()
            self.expect(';')

    def skip_block(self):
        c = self.adv()
        if not c.is_('begin', 'asm'):
            raise SyntaxError(f'{self.path}:{c.line}: expected begin/asm, got {c.val!r}')
        depth = 1
        prev = c
        while depth:
            c = self.adv()
            if c.kind == 'eof':
                raise SyntaxError(f'{self.path}: unterminated block')
            after_at = prev.kind == 'sym' and prev.val == '@'
            prev = c
            if c.kind == 'id' and not after_at:
                v = c.val.lower()
                if v in ('begin', 'case', 'asm'):
                    depth += 1
                elif v == 'end':
                    depth -= 1


def parse_file(path) -> UnitInfo:
    with open(path, encoding='latin-1') as f:
        text = f.read()
    return Parser(text, str(path)).parse()


# ---------------------------------------------------------------- layout engine
BUILTIN_SIZE = {
    'byte': 1, 'shortint': 1, 'boolean': 1, 'char': 1, 'bytebool': 1, 'integer': 2, 'word': 2, 'wordbool': 2,
    'longint': 4, 'longbool': 4, 'pointer': 4, 'pchar': 4, 'real': 6, 'single': 4, 'double': 8, 'extended': 10,
    'comp': 8, 'text': 256, 'string': 256, 'thandle': 2, 'hwnd': 2,
    # Dos
    'registers': 20, 'datetime': 12, 'searchrec': 43, 'pathstr': 80, 'dirstr': 68, 'namestr': 9, 'extstr': 5,
    'comstr': 128, 'filerec': 128, 'textrec': 256,
}
ORD_RANGE = {'byte': (0, 255), 'shortint': (-128, 127), 'boolean': (0, 1), 'char': (0, 255), 'bytebool': (0, 255),
             'integer': (-32768, 32767), 'word': (0, 65535), 'longint': (-2 ** 31, 2 ** 31 - 1)}
BUILTIN_CONST = {'true': 1, 'false': 0, 'maxint': 32767, 'maxlongint': 2 ** 31 - 1}


class Unresolved(Exception):
    pass


class World:
    def __init__(self, units):
        self.units = {u.name.lower(): u for u in units}
        self.cache = {}
        self.enum_vals = {}
        for u in units:
            d = {}
            for ln, (n, ast, line, ifc) in u.types.items():
                self._collect_enums(ast, d)
            self.enum_vals[u.name.lower()] = d

    def _collect_enums(self, ast, d):
        if not isinstance(ast, tuple):
            return
        if ast[0] == 'enum':
            for i, n in enumerate(ast[1]):
                d[n.lower()] = i
        elif ast[0] == 'array':
            for a in ast[1]:
                self._collect_enums(a, d)
            self._collect_enums(ast[2], d)
        elif ast[0] == 'record':
            for _, t, _l in ast[1]:
                self._collect_enums(t, d)

    def chain(self, uname):
        """Unit followed by its used units, latest first (name lookup order)."""
        u = self.units[uname.lower()]
        out = [u]
        for n in reversed(u.uses):
            if n.lower() in self.units:
                out.append(self.units[n.lower()])
        return out

    # names
    def find_type(self, name, uname):
        if '.' in name:
            un, n = name.split('.', 1)
            if un.lower() in self.units:
                t = self.units[un.lower()].types.get(n.lower())
                if t:
                    return self.units[un.lower()], t
            raise Unresolved(name)
        for k, u in enumerate(self.chain(uname)):
            t = u.types.get(name.lower())
            if t and (k == 0 or t[3]):
                return u, t
        return None, None

    def const_value(self, name, uname):
        n = name.lower()
        if n in BUILTIN_CONST:
            return BUILTIN_CONST[n]
        for k, u in enumerate(self.chain(uname)):
            c = u.consts.get(n)
            if c:
                return self.eval(c[1], u.name)
            if n in self.enum_vals[u.name.lower()]:
                return self.enum_vals[u.name.lower()][n]
        raise Unresolved(name)

    def eval(self, ast, uname):
        toks = ast[1] if ast and ast[0] == 'expr' else ast
        pos = [0]

        def cur():
            return toks[pos[0]] if pos[0] < len(toks) else None

        def take():
            t = toks[pos[0]]
            pos[0] += 1
            return t

        def prim():
            t = cur()
            if t is None:
                raise Unresolved('expr')
            if t.kind == 'sym' and t.val == '(':
                take()
                v = expr()
                if cur() and cur().val == ')':
                    take()
                return v
            if t.kind == 'sym' and t.val == '-':
                take()
                return -prim()
            if t.kind == 'sym' and t.val == '+':
                take()
                return prim()
            if t.kind == 'id' and t.val.lower() == 'not':
                take()
                return ~prim()
            take()
            if t.kind == 'num':
                v = t.val
                if v.startswith('$'):
                    return int(v[1:], 16)
                if '.' in v or 'e' in v.lower():
                    return float(v)
                return int(v)
            if t.kind == 'str':
                s = t.val
                if s.startswith('#'):
                    return int(s[2:], 16) if s[1] == '$' else int(s[1:])
                s = s[1:-1].replace("''", "'")
                if len(s) == 1:
                    return ord(s)
                raise Unresolved('string const')
            if t.kind == 'id':
                nm = t.val.lower()
                if cur() and cur().val == '(' and nm in ('ord', 'chr', 'sizeof', 'high', 'low', 'succ', 'pred', 'hi', 'lo',
                                                         'length', 'abs', 'swap'):
                    take()
                    depth, sub = 1, []
                    while depth:
                        x = take()
                        if x.val == '(':
                            depth += 1
                        elif x.val == ')':
                            depth -= 1
                            if not depth:
                                break
                        sub.append(x)
                    if nm in ('sizeof', 'high', 'low'):
                        tn = ' '.join(x.val for x in sub)
                        ast2 = ('ident', tn.replace(' . ', '.'))
                        if nm == 'sizeof':
                            r = self.size_of(ast2, uname)
                            if r is None:
                                raise Unresolved(tn)
                            return r
                        lo, hi = self.ord_bounds(ast2, uname)
                        return hi if nm == 'high' else lo
                    v = self.eval(('expr', sub), uname)
                    return {'ord': v, 'chr': v, 'succ': v + 1, 'pred': v - 1, 'hi': (v >> 8) & 255, 'lo': v & 255,
                            'abs': abs(v), 'swap': ((v & 255) << 8) | (v >> 8), 'length': v}[nm]
                if nm in ('low', 'high') and False:
                    pass
                return self.const_value(t.val, uname)
            raise Unresolved(t.val)

        def term():
            v = prim()
            while cur() and cur().val.lower() in ('*', 'div', 'mod', 'shl', 'shr', 'and', '/'):
                op = take().val.lower()
                r = prim()
                v = {'*': lambda: v * r, 'div': lambda: int(v / r) if r else 0, 'mod': lambda: v % r, 'shl': lambda: v << r,
                     'shr': lambda: v >> r, 'and': lambda: v & r, '/': lambda: v / r}[op]()
            return v

        def expr():
            v = term()
            while cur() and cur().val.lower() in ('+', '-', 'or', 'xor'):
                op = take().val.lower()
                r = term()
                v = {'+': lambda: v + r, '-': lambda: v - r, 'or': lambda: v | r, 'xor': lambda: v ^ r}[op]()
            return v

        return expr()

    # types
    def resolve(self, ast, uname):
        """Follow identifier aliases: returns (ast, unit) of a non-ident type, or ('builtin', name)."""
        seen = 0
        while ast and ast[0] == 'ident' and seen < 20:
            seen += 1
            n = ast[1]
            if '.' not in n and n.lower() in BUILTIN_SIZE and not self._shadowed(n, uname):
                return ('builtin', n.lower()), uname
            u, t = self.find_type(n, uname)
            if t is None:
                if n.lower() in BUILTIN_SIZE:
                    return ('builtin', n.lower()), uname
                raise Unresolved(n)
            ast, uname = t[1], u.name
        return ast, uname

    def _shadowed(self, n, uname):
        return False

    def ord_bounds(self, ast, uname):
        r, un = self.resolve(ast, uname)
        if r[0] == 'builtin':
            if r[1] in ORD_RANGE:
                return ORD_RANGE[r[1]]
            raise Unresolved(r[1])
        if r[0] == 'range':
            return int(self.eval(r[1], un)), int(self.eval(r[2], un))
        if r[0] == 'enum':
            return 0, len(r[1]) - 1
        raise Unresolved(str(r[0]))

    def size_of(self, ast, uname):
        try:
            return self._size(ast, uname)
        except Unresolved:
            return None

    def _size(self, ast, uname):
        r, un = self.resolve(ast, uname)
        k = r[0]
        if k == 'builtin':
            return BUILTIN_SIZE[r[1]]
        if k == 'range':
            lo, hi = self.ord_bounds(r, un)
            if lo >= 0 and hi <= 255 or lo >= -128 and hi <= 127:
                return 1
            if lo >= 0 and hi <= 65535 or lo >= -32768 and hi <= 32767:
                return 2
            return 4
        if k == 'enum':
            return 1 if len(r[1]) <= 256 else 2
        if k == 'string':
            n = r[1]
            return (int(self.eval(n, un)) if isinstance(n, tuple) else n) + 1
        if k == 'ptr' or k == 'proc':
            return 4
        if k == 'file':
            return 128
        if k == 'set':
            lo, hi = self.ord_bounds(r[1], un)
            return hi // 8 - lo // 8 + 1
        if k == 'array':
            total = self._size(r[2], un)
            for ix in r[1]:
                lo, hi = self.ord_bounds(ix, un)
                total *= hi - lo + 1
            return total
        if k == 'record':
            return self.layout(r, un)[1]
        raise Unresolved(k)

    def layout(self, rec, uname):
        """-> (fields [(name, offset, size, ast)], total size)."""
        off, out = 0, []
        for n, t, _l in rec[1]:
            s = self._size(t, uname)
            out.append((n, off, s, t))
            off += s
        if rec[2]:
            best = 0
            for f2, v2 in rec[2][2]:
                sub = ('record', f2, v2)
                fl, tot = self.layout(sub, uname)
                for n, o, s, t in fl:
                    out.append((n, off + o, s, t))
                best = max(best, tot)
            off += best
        return out, off

    # printing
    def type_text(self, ast):
        if ast is None:
            return ''
        k = ast[0]
        if k == 'ident':
            return ast[1]
        if k == 'builtin':
            return ast[1]
        if k == 'expr':
            return ' '.join(t.val for t in ast[1]).replace(' . ', '.').replace('( ', '(').replace(' )', ')')
        if k == 'range':
            return self.type_text(ast[1]) + '..' + self.type_text(ast[2])
        if k == 'array':
            return 'array[' + ', '.join(self.type_text(i) for i in ast[1]) + '] of ' + self.type_text(ast[2])
        if k == 'openarray':
            return 'array of ' + self.type_text(ast[1])
        if k == 'ptr':
            return '^' + self.type_text(ast[1])
        if k == 'string':
            return 'string' if ast[1] == 255 else 'string[' + (self.type_text(ast[1]) if isinstance(ast[1], tuple) else str(ast[1])) + ']'
        if k == 'set':
            return 'set of ' + self.type_text(ast[1])
        if k == 'file':
            return 'file' + (' of ' + self.type_text(ast[1]) if ast[1] else '')
        if k == 'record':
            return 'record'
        if k == 'enum':
            return '(' + ', '.join(ast[1]) + ')'
        if k == 'proc':
            return ast[1]
        return k
