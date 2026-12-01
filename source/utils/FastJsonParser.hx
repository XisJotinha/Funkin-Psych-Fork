package utils;

class FastJsonParser
{
	static var POW10:Array<Float> = [
		1e0, 1e1, 1e2, 1e3, 1e4, 1e5, 1e6, 1e7, 1e8, 1e9, 1e10, 1e11,
		1e12, 1e13, 1e14, 1e15, 1e16, 1e17, 1e18, 1e19, 1e20, 1e21, 1e22
	];

	public static function parse(str:String):Dynamic
	{
		var parser:FastJsonParser = new FastJsonParser(str);
		active = parser;
		try {
			var result:Dynamic = parser.doParse();
			if(active == parser) active = null;
			return result;
		} catch(e:Dynamic) {
			if(active == parser) active = null;
			throw e;
		}
	}

	static var active:FastJsonParser = null;

	public static function progress():Float
	{
		var parser:FastJsonParser = active;
		if (parser == null || parser.str == null || parser.str.length == 0) return -1;
		return Math.min(1, parser.pos / parser.str.length);
	}

	var str:String;
	var pos:Int;

	function new(str:String)
	{
		this.str = str;
		this.pos = 0;
	}

	function doParse():Dynamic
	{
		var result = parseRec();
		var c;
		while(!StringTools.isEof(c = nextChar()))
		{
			switch(c)
			{
				case ' '.code, '\r'.code, '\n'.code, '\t'.code:
				default:
					invalidChar();
			}
		}
		return result;
	}

	function parseRec():Dynamic
	{
		while (true)
		{
			var c = nextChar();
			switch(c)
			{
				case ' '.code, '\r'.code, '\n'.code, '\t'.code:
				case '{'.code:
					var obj = {}, field = null, comma:Null<Bool> = null;
					while (true)
					{
						var c = nextChar();
						switch(c)
						{
							case ' '.code, '\r'.code, '\n'.code, '\t'.code:
							case '}'.code:
								if(field != null || comma == false) invalidChar();
								return obj;
							case ':'.code:
								if (field == null) invalidChar();
								Reflect.setField(obj, field, parseRec());
								field = null;
								comma = true;
							case ','.code:
								if(comma) comma = false else invalidChar();
							case '"'.code:
								if (field != null || comma) invalidChar();
								field = parseString();
							default:
								invalidChar();
						}
					}
				case '['.code:
					var arr:Array<Dynamic> = [], comma:Null<Bool> = null;
					while (true)
					{
						var c = nextChar();
						switch(c)
						{
							case ' '.code, '\r'.code, '\n'.code, '\t'.code:
							case ']'.code:
								if (comma == false) invalidChar();
								return arr;
							case ','.code:
								if(comma) comma = false else invalidChar();
							default:
								if(comma) invalidChar();
								pos--;
								arr.push(parseRec());
								comma = true;
						}
					}
				case 't'.code:
					var save = pos;
					if(nextChar() != 'r'.code || nextChar() != 'u'.code || nextChar() != 'e'.code)
					{
						pos = save;
						invalidChar();
					}
					return true;
				case 'f'.code:
					var save = pos;
					if (nextChar() != 'a'.code || nextChar() != 'l'.code || nextChar() != 's'.code || nextChar() != 'e'.code)
					{
						pos = save;
						invalidChar();
					}
					return false;
				case 'n'.code:
					var save = pos;
					if (nextChar() != 'u'.code || nextChar() != 'l'.code || nextChar() != 'l'.code)
					{
						pos = save;
						invalidChar();
					}
					return null;
				case '"'.code:
					return parseString();
				case '0'.code, '1'.code, '2'.code, '3'.code, '4'.code, '5'.code, '6'.code, '7'.code, '8'.code, '9'.code, '-'.code:
					return parseNumber(c);
				default:
					invalidChar();
			}
		}
	}

	function parseString():String
	{
		var start = pos;
		var buf:StringBuf = null;
		#if target.unicode
		var prev = -1;
		inline function cancelSurrogate()
		{
			buf.addChar(0xFFFD);
			prev = -1;
		}
		#end
		while (true)
		{
			var c = nextChar();
			if(c == '"'.code) break;
			if (c == '\\'.code)
			{
				if (buf == null) buf = new StringBuf();
				buf.addSub(str, start, pos - start - 1);
				c = nextChar();
				#if target.unicode
				if(c != "u".code && prev != -1) cancelSurrogate();
				#end
				switch(c)
				{
					case "r".code:
						buf.addChar("\r".code);
					case "n".code:
						buf.addChar("\n".code);
					case "t".code:
						buf.addChar("\t".code);
					case "b".code:
						buf.addChar(8);
					case "f".code:
						buf.addChar(12);
					case "/".code, '\\'.code, '"'.code:
						buf.addChar(c);
					case 'u'.code:
						var uc:Int = Std.parseInt("0x" + str.substr(pos, 4));
						pos += 4;
						#if !target.unicode
						if(uc <= 0x7F)
							buf.addChar(uc);
						else if(uc <= 0x7FF)
						{
							buf.addChar(0xC0 | (uc >> 6));
							buf.addChar(0x80 | (uc & 63));
						}
						else if(uc <= 0xFFFF)
						{
							buf.addChar(0xE0 | (uc >> 12));
							buf.addChar(0x80 | ((uc >> 6) & 63));
							buf.addChar(0x80 | (uc & 63));
						}
						else
						{
							buf.addChar(0xF0 | (uc >> 18));
							buf.addChar(0x80 | ((uc >> 12) & 63));
							buf.addChar(0x80 | ((uc >> 6) & 63));
							buf.addChar(0x80 | (uc & 63));
						}
						#else
						if(prev != -1)
						{
							if(uc < 0xDC00 || uc > 0xDFFF)
								cancelSurrogate();
							else
							{
								buf.addChar(((prev - 0xD800) << 10) + (uc - 0xDC00) + 0x10000);
								prev = -1;
							}
						}
						else if(uc >= 0xD800 && uc <= 0xDBFF)
							prev = uc;
						else
							buf.addChar(uc);
						#end
					default:
						throw "Invalid escape sequence \\" + String.fromCharCode(c) + " at position " + (pos - 1);
				}
				start = pos;
			}
			#if !(target.unicode)
			else if (c >= 0x80)
			{
				pos++;
				if (c >= 0xFC) pos += 4;
				else if(c >= 0xF8) pos += 3;
				else if(c >= 0xF0) pos += 2;
				else if(c >= 0xE0) pos++;
			}
			#end
			else if(StringTools.isEof(c))
				throw "Unclosed string";
		}
		#if target.unicode
		if(prev != -1) cancelSurrogate();
		#end
		if (buf == null) return str.substr(start, pos - start - 1);
		buf.addSub(str, start, pos - start - 1);
		return buf.toString();
	}

	function parseNumber(c:Int):Dynamic
	{
		var start = pos - 1;
		var minus = c == '-'.code, digit = !minus, zero = c == '0'.code;
		var point = false, e = false, pm = false, end = false;

		var negative = minus;
		var mantissa:Float = minus ? 0.0 : (c - '0'.code) * 1.0;
		var sigDigits:Int = c > '0'.code ? 1 : 0;
		var fracDigits:Int = 0;

		while (true)
		{
			c = nextChar();
			switch(c)
			{
				case '0'.code, '1'.code, '2'.code, '3'.code, '4'.code, '5'.code, '6'.code, '7'.code, '8'.code, '9'.code:
					if(zero && !point) invalidNumber(start);
					if(minus)
					{
						minus = false;
						zero = c == '0'.code;
					}
					else if (c != '0'.code)
						zero = false;
					digit = true;
					if(!e)
					{
						var d = c - '0'.code;
						if(sigDigits > 0 || d != 0) sigDigits++;
						mantissa = mantissa * 10.0 + d;
						if (point) fracDigits++;
					}
				case '.'.code:
					if(minus || point || e) invalidNumber(start);
					digit = false;
					point = true;
				case 'e'.code, 'E'.code:
					if(minus || zero || e) invalidNumber(start);
					digit = false;
					e = true;
				case '+'.code, '-'.code:
					if (!e || pm) invalidNumber(start);
					digit = false;
					pm = true;
				default:
					if(!digit) invalidNumber(start);
					pos--;
					end = true;
			}
			if(end) break;
		}

		var f:Float;
		if(e || sigDigits > 15 || fracDigits > 22)
			f = Std.parseFloat(str.substr(start, pos - start));
		else
		{
			f = fracDigits == 0 ? mantissa : mantissa / POW10[fracDigits];
			if(negative) f = -f;
		}
		if(point) return f;
		var i = Std.int(f);
		return if(i == f) i else f;
	}

	inline function nextChar()
		return StringTools.fastCodeAt(str, pos++);

	function invalidChar()
	{
		pos--;
		throw "Invalid char " + StringTools.fastCodeAt(str, pos) + " at position " + pos;
	}

	function invalidNumber(start:Int)
		throw "Invalid number at position " + start + ": " + str.substr(start, pos - start);
}
