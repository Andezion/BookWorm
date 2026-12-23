import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

abstract final class SampleBooks {
  static const fb2 = '''<?xml version="1.0" encoding="utf-8"?>
<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0" xmlns:l="http://www.w3.org/1999/xlink">
  <description>
    <title-info>
      <genre>sf_fantasy</genre>
      <author><first-name>Joanne</first-name><last-name>Rowling</last-name></author>
      <book-title>Гарри Поттер и философский камень</book-title>
      <annotation><p>A boy learns he is a wizard.</p></annotation>
      <date>1997</date>
      <lang>ru</lang>
      <sequence name="Гарри Поттер" number="1"/>
    </title-info>
  </description>
  <body>
    <title><p>Harry Potter</p></title>
    <section>
      <title><p>Глава 1</p><p>Мальчик, который выжил</p></title>
      <p>Mr and Mrs Dursley were <emphasis>proud</emphasis> to say that they were <strong>perfectly normal</strong>.</p>
      <empty-line/>
      <p>Second paragraph.</p>
    </section>
    <section>
      <title><p>Глава 2</p></title>
      <epigraph><p>An epigraph.</p></epigraph>
      <p>Chapter two text.</p>
    </section>
  </body>
</FictionBook>''';

  static const txt = '''Chapter 1

It was a bright cold day in April.

The clocks were striking thirteen.

Chapter 2

Second chapter paragraph.
''';

  static Uint8List epub() {
    final archive = Archive();
    void add(String name, String content) => archive.addFile(ArchiveFile.string(name, content));

    add('mimetype', 'application/epub+zip');
    add('META-INF/container.xml', '''<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>''');
    add('OEBPS/content.opf', '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="id">test-1</dc:identifier>
    <dc:title>Dune</dc:title>
    <dc:creator>Frank Herbert</dc:creator>
    <dc:language>en-US</dc:language>
    <dc:date>1965-08-01</dc:date>
    <dc:subject>Science Fiction</dc:subject>
    <dc:description>&lt;p&gt;Spice &amp;amp; sand.&lt;/p&gt;</dc:description>
    <meta name="calibre:series" content="Dune"/>
    <meta name="calibre:series_index" content="1"/>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="c1" href="text/ch1.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="text/ch2.xhtml" media-type="application/xhtml+xml"/>
    <item id="img" href="images/map.png" media-type="image/png"/>
  </manifest>
  <spine><itemref idref="c1"/><itemref idref="c2"/></spine>
</package>''');
    add('OEBPS/nav.xhtml', '''<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><body>
<nav epub:type="toc"><ol>
<li><a href="text/ch1.xhtml">Book One: Dune</a></li>
<li><a href="text/ch2.xhtml#start">Book Two: Muad'Dib</a></li>
</ol></nav></body></html>''');
    add('OEBPS/text/ch1.xhtml', '''<html xmlns="http://www.w3.org/1999/xhtml"><head><title>c1</title><style>p{}</style></head><body>
<h1>Book One</h1>
<p>A beginning is the time for taking the <i>most delicate</i> care.</p>
<p><img src="../images/map.png" alt="Map"/></p>
<blockquote><p>Fear is the mind-killer.</p></blockquote>
</body></html>''');
    add('OEBPS/text/ch2.xhtml', '''<html xmlns="http://www.w3.org/1999/xhtml"><body>
<h2 id="start">Muad'Dib</h2><p>Second <b>chapter</b>.</p><ul><li>One</li><li>Two</li></ul>
</body></html>''');
    archive.addFile(ArchiveFile.bytes('OEBPS/images/map.png', _png));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static final _png = base64.decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );

  static Future<File> write(Directory dir, String name, List<int> bytes) async {
    final f = File('${dir.path}${Platform.pathSeparator}$name');
    await f.writeAsBytes(bytes);
    return f;
  }
}
