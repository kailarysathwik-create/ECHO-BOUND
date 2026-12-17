import zipfile
import xml.etree.ElementTree as ET

def read_docx(path):
    try:
        with zipfile.ZipFile(path) as docx:
            xml_content = docx.read('word/document.xml')
        tree = ET.XML(xml_content)
        WORD_NAMESPACE = '{http://schemas.openxmlformats.org/wordprocessingml/2006/main}'
        PARA = WORD_NAMESPACE + 'p'
        TEXT = WORD_NAMESPACE + 't'
        paragraphs = []
        for paragraph in tree.iter(PARA):
            texts = [node.text for node in paragraph.iter(TEXT) if node.text]
            if texts:
                paragraphs.append(''.join(texts))
        return '\n'.join(paragraphs)
    except Exception as e:
        return str(e)

with open('s:/ECHO BOUND/output.txt', 'w', encoding='utf-8') as f:
    f.write("--- CHARACTER SKETCH ---\n")
    f.write(read_docx('s:/ECHO BOUND/CHARACTER SKETCH.docx') + '\n')
    f.write("\n--- ECHOBOUND ---\n")
    f.write(read_docx('s:/ECHO BOUND/ECHOBOUND.docx') + '\n')
    f.write("\n--- ANTIGRAVITY PROMPT ---\n")
    f.write(read_docx('s:/ECHO BOUND/ANTIGRAVITY PROMPT and TEASER.docx') + '\n')
