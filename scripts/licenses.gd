extends RefCounted
## LICENSES window text (SETTINGS > LICENSES): the open source notices the shipped game must carry.
## Godot's own notices come from the engine itself (the same in the export templates), the rest are
## the files that ship with the game: the font, the AdMob plugin (addons/admob, with its own font)
## and the Google Play Billing plugin. A new plugin or font goes in OTHERS.

const OFL := """-----------------------------------------------------------
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007
-----------------------------------------------------------

PREAMBLE
The goals of the Open Font License (OFL) are to stimulate worldwide
development of collaborative font projects, to support the font creation
efforts of academic and linguistic communities, and to provide a free and
open framework in which fonts may be shared and improved in partnership
with others.

The OFL allows the licensed fonts to be used, studied, modified and
redistributed freely as long as they are not sold by themselves. The
fonts, including any derivative works, can be bundled, embedded, 
redistributed and/or sold with any software provided that any reserved
names are not used by derivative works. The fonts and derivatives,
however, cannot be released under any other type of license. The
requirement for fonts to remain under this license does not apply
to any document created using the fonts or their derivatives.

DEFINITIONS
"Font Software" refers to the set of files released by the Copyright
Holder(s) under this license and clearly marked as such. This may
include source files, build scripts and documentation.

"Reserved Font Name" refers to any names specified as such after the
copyright statement(s).

"Original Version" refers to the collection of Font Software components as
distributed by the Copyright Holder(s).

"Modified Version" refers to any derivative made by adding to, deleting,
or substituting -- in part or in whole -- any of the components of the
Original Version, by changing formats or by porting the Font Software to a
new environment.

"Author" refers to any designer, engineer, programmer, technical
writer or other person who contributed to the Font Software.

PERMISSION & CONDITIONS
Permission is hereby granted, free of charge, to any person obtaining
a copy of the Font Software, to use, study, copy, merge, embed, modify,
redistribute, and sell modified and unmodified copies of the Font
Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components,
in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy
contains the above copyright notice and this license. These can be
included either as stand-alone text files, human-readable headers or
in the appropriate machine-readable metadata fields within text or
binary files as long as those fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font
Name(s) unless explicit written permission is granted by the corresponding
Copyright Holder. This restriction only applies to the primary font name as
presented to the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any
Modified Version, except to acknowledge the contribution(s) of the
Copyright Holder(s) and the Author(s) or with their explicit written
permission.

5) The Font Software, modified or unmodified, in part or in whole,
must be distributed entirely under this license, and must not be
distributed under any other license. The requirement for fonts to
remain under this license does not apply to any document created
using the Font Software.

TERMINATION
This license becomes null and void if any of the above conditions are
not met.

DISCLAIMER
THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT
OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE
COPYRIGHT HOLDER BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
INCLUDING ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL
DAMAGES, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM
OTHER DEALINGS IN THE FONT SOFTWARE."""

const MIT := """Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE."""

## [title, copyright line(s), license name, license text] for everything that is not the engine
const OTHERS := [
	["Lilita One font", "Copyright (c) 2011 Juan Montoreano, with Reserved Font Name Lilita", "SIL Open Font License 1.1", "ofl"],
	["Skippin One font (Lilita One with accented letters from Baloo 2)", "Copyright (c) 2011 Juan Montoreano; Copyright 2019 The Baloo 2 Project Authors (https://github.com/EkType/Baloo2)", "SIL Open Font License 1.1", "ofl"],
	["Baloo 2, Baloo Bhai 2, Baloo Bhaijaan 2, Baloo Da 2, Baloo Tammudu 2, Baloo Thambi 2 fonts (cut to the game's letters, line height adjusted)", "Copyright 2019 The Baloo 2 Project Authors (https://github.com/EkType/Baloo2)", "SIL Open Font License 1.1", "ofl"],
	["Fira Sans Condensed font (cut to the game's letters)", "Digitized data copyright 2012-2016, The Mozilla Foundation and Telefonica S.A.", "SIL Open Font License 1.1", "ofl"],
	["M PLUS Rounded 1c font (cut to the game's letters)", "Copyright 2016 The Rounded M+ Project Authors", "SIL Open Font License 1.1", "ofl"],
	["Jua font (cut to the game's letters)", "Copyright 2018 The BM JUA Project Authors", "SIL Open Font License 1.1", "ofl"],
	["Noto Sans SC and Noto Sans TC fonts (cut to the game's letters)", "Copyright 2014-2021 Adobe (http://www.adobe.com/), with Reserved Font Name 'Source'", "SIL Open Font License 1.1", "ofl"],
	["Fredoka font (cut to the game's letters)", "Copyright 2016 The Fredoka Project Authors (https://github.com/hafontia/Fredoka-One)", "SIL Open Font License 1.1", "ofl"],
	["Kanit font (cut to the game's letters)", "Copyright 2020 The Kanit Project Authors (https://github.com/cadsondemak/kanit)", "SIL Open Font License 1.1", "ofl"],
	["Noto Sans SC font (AdMob plugin)", "Copyright 2014-2021 Adobe (http://www.adobe.com/), with Reserved Font Name 'Source'", "SIL Open Font License 1.1", "ofl"],
	["Godot AdMob plugin", "Copyright (c) 2020-present Poing Studios", "MIT License", "mit"],
	["Godot Google Play Billing plugin", "Copyright (c) 2020 Godot Engine contributors", "MIT License", "mit"],
	["Notification Scheduler plugin", "Copyright (c) Godot Mobile Plugins", "MIT License", "mit"],
	["Godot iOS plugin for In-App purchase", "Copyright (c) 2025-2026 Hiroki Taira and contributors", "MIT License", "mit"],
]

const GOOGLE := "Google Mobile Ads SDK, User Messaging Platform and Google Play Billing Library: Copyright Google LLC, used under Google's terms of service."


## The window's text as [heading, body] pairs, in reading order
static func sections() -> Array:
	var out := []
	out.append(["Godot Engine", "This game uses Godot Engine, available under the following license:\n\n" + reflow(Engine.get_license_text())])
	for o in OTHERS:
		out.append([String(o[0]), "%s\n%s" % [o[1], o[2]]])
	out.append(["Google", GOOGLE])
	out.append(["MIT License", reflow(MIT)])
	out.append(["SIL Open Font License 1.1", reflow(OFL)])
	# The engine's third-party parts, then the full texts of their licenses
	var parts := PackedStringArray()
	for c in Engine.get_copyright_info():
		var lines := PackedStringArray()
		for p in c["parts"]:
			for cr in p["copyright"]:
				lines.append("(c) " + String(cr))
			lines.append(String(p["license"]))
		parts.append(String(c["name"]) + "\n" + "\n".join(lines))
	out.append(["Godot Engine third-party parts", "Portions of Godot Engine were provided under the following licenses:\n\n" + "\n\n".join(parts)])
	var info := Engine.get_license_info()
	for k in info:
		out.append([String(k), reflow(String(info[k]))])
	return out


## License files are hard-wrapped at ~80 columns: on a phone that leaves ragged half lines, so the
## lines of a paragraph are joined back (list items, indented lines and blank lines kept) and
## ruler lines of dashes dropped
static func reflow(text: String) -> String:
	var out := PackedStringArray()
	var para := ""
	for raw in text.strip_edges().split("\n"):
		var line := raw.strip_edges(false, true)
		var bare := line.strip_edges()
		if bare.replace("-", "").replace("=", "") == "" and bare.length() > 3:
			continue
		var starts_item := bare.length() > 1 and (bare[0] in ["-", "*", "("] or (bare[0].is_valid_int() and bare.find(".") in [1, 2]))
		if bare == "" or starts_item or line.begins_with(" ") or line.begins_with("\t"):
			if para != "":
				out.append(para)
			para = ""
			if bare == "":
				out.append("")
				continue
			para = bare
		else:
			para = bare if para == "" else para + " " + bare
	if para != "":
		out.append(para)
	return "\n".join(out)
