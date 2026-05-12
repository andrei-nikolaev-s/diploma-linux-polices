import xml.etree.ElementTree as ET
import re
from docx.document import Document as DocumentObject
from docx import Document
from docx.shared import Pt, Cm, Mm
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.style import WD_STYLE_TYPE

TEMPLATE = "template/template.docx"
TEMPALTE_XML = "template/template.xml"
OUTPUT_DOCX = "data/diploma.docx"

def get_or_add_style(doc: DocumentObject, style_name: str):
    try:
        style_id = doc.styles.get_style_id(style_name, WD_STYLE_TYPE.PARAGRAPH)
        if not style_id:
            raise ValueError
    
        style = doc.styles.get_by_id(style_id, WD_STYLE_TYPE.PARAGRAPH)
        if not style:
            raise ValueError
    except:
        style = doc.styles.add_style(style_name, WD_STYLE_TYPE.PARAGRAPH)
    
    return style

def setup_document(docx_file: str):
    doc = Document(docx_file)
    
    # Стиль для параграфа по умолчанию (Default Paragraph)
    default_style = get_or_add_style(doc, 'Default Paragraph')
    default_font = default_style.font
    default_font.name = 'Times New Roman'
    default_font.size = Pt(14)
    paragraph_format = default_style.paragraph_format
    paragraph_format.line_spacing = 1.5
    paragraph_format.first_line_indent = Cm(1.25)
    paragraph_format.left_indent = Mm(5)
    paragraph_format.right_indent = Mm(5)
    paragraph_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    paragraph_format.space_after = Pt(0)

    # Стиль для параграфа приложений, примечаний, сносок и примеров (Small Paragraph)
    small_style = get_or_add_style(doc, 'Small Paragraph')
    small_font = small_style.font
    small_font.name = 'Times New Roman'
    small_font.size = Pt(12)
    small_format = small_style.paragraph_format
    small_format.line_spacing = 1.5
    small_format.first_line_indent = Cm(1.25)
    small_format.left_indent = Mm(5)
    small_format.right_indent = Mm(5)
    small_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    small_format.space_after = Pt(0)

    # Настройка стиля Заголовок 1 (h1)
    h1_style = doc.styles.add_style('GostHeading1', WD_STYLE_TYPE.PARAGRAPH)
    h1_font = h1_style.font
    h1_font.name = 'Times New Roman'
    h1_font.size = Pt(16)
    h1_font.bold = True
    h1_font.color.rgb = None # Черный
    h1_format = h1_style.paragraph_format
    h1_format.line_spacing = 1
    h1_format.left_indent = Mm(5)
    h1_format.right_indent = Mm(5)
    h1_format.space_after = Pt(0)
    h1_format.alignment = WD_ALIGN_PARAGRAPH.CENTER

    # Настройка стиля Заголовок 2(h2)
    h2_style = doc.styles.add_style('GostHeading2', WD_STYLE_TYPE.PARAGRAPH)
    h2_font = h2_style.font
    h2_font.name = 'Times New Roman'
    h2_font.size = Pt(16)
    h2_font.bold = True
    h2_font.color.rgb = None # Черный
    h2_format = h2_style.paragraph_format
    h2_format.line_spacing = 1
    h2_format.left_indent = Mm(5)
    h2_format.right_indent = Mm(5)
    h2_format.first_line_indent = Cm(1.25)
    h2_format.space_before = Pt(0)
    h2_format.space_after = Pt(0)
    h2_format.alignment = WD_ALIGN_PARAGRAPH.LEFT
    
    # Настройка стиля Заголовок 3 (h3)
    h3_style = doc.styles.add_style('GostHeading3', WD_STYLE_TYPE.PARAGRAPH)
    h3_font = h3_style.font
    h3_font.name = 'Times New Roman'
    h3_font.size = Pt(14)
    h3_font.bold = True
    h3_font.color.rgb = None
    h3_format = h3_style.paragraph_format
    h3_format.line_spacing = 1
    h3_format.first_line_indent = Cm(1.25)
    h3_format.left_indent = Mm(5)
    h3_format.right_indent = Mm(5)
    h3_format.space_before = Pt(0)
    h3_format.space_after = Pt(0)
    h3_format.alignment = WD_ALIGN_PARAGRAPH.LEFT

    return doc

def parse_xml_to_docx(xml_file: str, input_docx_file: str, output_docx_file: str):
    tree = ET.parse(xml_file)
    root = tree.getroot()
    doc = setup_document(input_docx_file)

    for sec_idx, section in enumerate(root.findall('section')):
        if sec_idx > 0:
            doc.add_page_break()
        
        last_header = False
        for elem in section:
            if last_header:
                doc.add_paragraph(style='GostHeading3')
                doc.add_paragraph(style='GostHeading3')

            if re.match(r'h\d', elem.tag):
                if elem.tag == 'h1':
                    doc.add_paragraph(elem.get('text'), style='GostHeading1')
                elif elem.tag == 'h2':
                    doc.add_paragraph(elem.get('text'), style='GostHeading2')
                elif elem.tag == 'h3':
                    doc.add_paragraph(elem.get('text'), style='GostHeading3')
                
                last_header = True
            else:
                if elem.tag == 'p':
                    # Обработка текста и цитат
                    p = doc.add_paragraph(style='Default Paragraph')
                    if elem.text:
                        p.add_run(elem.text)
                    for child in elem:
                        if child.tag == 'cite':
                            cite_text = f"[{child.get('id')}"
                            if child.get('page'):
                                cite_text += f", c. {child.get('page')}"
                            cite_text += "]"
                            p.add_run(cite_text)
                        if child.tail:
                            p.add_run(child.tail)
                elif elem.tag == 'ul':
                    for li in elem.findall('li'):
                        p = doc.add_paragraph(f"- {li.text}", style='Default Paragraph')
                elif elem.tag == 'ol':
                    for idx, li in enumerate(elem.findall('li'), 1):
                        p = doc.add_paragraph(f"{idx}) {li.text}", style='Default Paragraph')
                elif elem.tag == 'image':
                    p = doc.add_paragraph()
                    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
                    p.add_run(f"[{elem.get('src')}]").bold = True
                    p_title = doc.add_paragraph(f"Рисунок X – {elem.get('title')}", style='Default Paragraph')
                    p_title.alignment = WD_ALIGN_PARAGRAPH.CENTER
                    p_title.paragraph_format.first_line_indent = 0
                elif elem.tag == 'table':
                    title = elem.get('title')
                    doc.add_paragraph(f"Таблица X – {title}", style='Default Paragraph')
                    rows = elem.findall('tr')
                    if rows:
                        cols_count = max(len(row.findall('th') + row.findall('td')) for row in rows)
                        table = doc.add_table(rows=len(rows), cols=cols_count)
                        table.style = 'Table Grid'
                        for r_idx, row in enumerate(rows):
                            cells = row.findall('th') + row.findall('td')
                            for c_idx, cell in enumerate(cells):
                                table.cell(r_idx, c_idx).text = cell.text if cell.text else ""
                elif elem.tag == 'formula':
                    p = doc.add_paragraph()
                    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
                    p.paragraph_format.first_line_indent = 0
                    p.add_run(f"{elem.get('text')}      ({elem.get('number')})")
                
                last_header = False

    doc.save(output_docx_file)
    print(f"Файл {output_docx_file} успешно создан!")

parse_xml_to_docx(TEMPALTE_XML, TEMPLATE, OUTPUT_DOCX)
