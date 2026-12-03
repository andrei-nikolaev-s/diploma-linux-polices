import xml.etree.ElementTree as ET
import re
import os
import sys
from PIL import Image, ImageOps
from docx import Document
from docx.shared import Pt, Cm, Mm
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.style import WD_STYLE_TYPE
from docx.enum.table import WD_ROW_HEIGHT_RULE

TEMPLATE = "template/template.docx"
TEMPALTE_XML = "template/template.xml"
OUTPUT_DOCX = "data/diploma.docx"
TEMP_IMG = "data/.tmp.png"

# Алфавит для нумерованных списков (по ГОСТ исключаются: Ё, З, Й, О, Ч, Ь, Ъ, Ы)
RU_ALPHABET = list("абвгдежиклмнпрстуфхцшщэюя")

USE_IMAGE_BORDER = "--image-border" in sys.argv or "-b" in sys.argv
IMAGE_WIDTH = Cm(14)
IMAGE_BORDER_WIDTH = Pt(4)


def setup_styles(doc):
    """Создает и настраивает все необходимые стили по ГОСТу"""
    styles = doc.styles

    def create_or_get_style(name, base_type=WD_STYLE_TYPE.PARAGRAPH):
        try:
            return styles[name]
        except KeyError:
            return styles.add_style(name, base_type)

    # Основной текст (14 шрифт, 1.5 интервал, абзацный отступ 1.25 см)
    main_style = create_or_get_style('GostMainText')
    main_style.font.name = 'Times New Roman'
    main_style.font.size = Pt(14)
    main_format = main_style.paragraph_format
    main_format.line_spacing = 1.5
    main_format.first_line_indent = Cm(1.25)
    main_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    main_format.space_before = Pt(0)
    main_format.space_after = Pt(0)
    main_format.left_indent = Mm(5)
    main_format.right_indent = Mm(3)

    additional_style = create_or_get_style('GostAdditionalText')
    additional_style.font.name = 'Times New Roman'
    additional_style.font.size = Pt(12)
    additional_format = additional_style.paragraph_format
    additional_format.line_spacing = 1.5
    additional_format.first_line_indent = Cm(1.25)
    additional_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    additional_format.space_before = Pt(0)
    additional_format.space_after = Pt(0)
    additional_format.left_indent = Mm(5)
    additional_format.right_indent = Mm(3)

    bullet_style = create_or_get_style('GostBullet')
    bullet_style.font.name = 'Times New Roman'
    bullet_style.font.size = Pt(14)
    bullet_format = bullet_style.paragraph_format
    bullet_format.line_spacing = 1.5
    bullet_format.first_line_indent = Cm(1.25)
    bullet_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    bullet_format.space_before = Pt(0)
    bullet_format.space_after = Pt(0)
    bullet_format.left_indent = Mm(5)
    bullet_format.right_indent = Mm(3)

    # Пустая строка (для отступов) - c красной строкой, чтобы маркеры ¶ стояли ровно
    empty_style = create_or_get_style('GostEmptyLine')
    empty_style.font.name = 'Times New Roman'
    empty_style.font.size = Pt(14)
    empty_format = empty_style.paragraph_format
    empty_format.left_indent = Mm(5)
    empty_format.right_indent = Mm(3)
    empty_format.line_spacing = 1
    empty_format.first_line_indent = Cm(1.25)
    empty_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    empty_format.space_before = Pt(0)
    empty_format.space_after = Pt(0)

    # Заголовок раздела (H1) - Введение, Заключение (по центру)
    h1_style = create_or_get_style('GostHeading1')
    h1_style.font.name = 'Times New Roman'
    h1_style.font.size = Pt(16)
    h1_style.font.bold = True
    h1_style.first_line_indent = Cm(1.25)
    h1_style.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.CENTER
    h1_style.paragraph_format.line_spacing = 1
    h1_style.paragraph_format.space_before = Pt(0)
    h1_style.paragraph_format.space_after = Pt(0)
    h1_style.left_indent = Mm(5)
    h1_style.right_indent = Mm(3)

    # Нумерованный заголовок раздела (H2) - 1 Теоретическая часть (по левому краю с отступом)
    h2_style = create_or_get_style('GostHeading2')
    h2_style.font.name = 'Times New Roman'
    h2_style.font.size = Pt(16)
    h2_style.font.bold = True
    h2_style.paragraph_format.first_line_indent = Cm(1.25)
    h2_style.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.LEFT
    h2_style.paragraph_format.line_spacing = 1
    h2_style.paragraph_format.space_before = Pt(0)
    h2_style.paragraph_format.space_after = Pt(0)
    h2_style.left_indent = Mm(5)
    h2_style.right_indent = Mm(3)

    # Заголовок подраздела (H3) - 1.1 Обзор систем... (14 шрифт)
    h3_style = create_or_get_style('GostHeading3')
    h3_style.font.name = 'Times New Roman'
    h3_style.font.size = Pt(14)
    h3_style.font.bold = True
    h3_style.paragraph_format.first_line_indent = Cm(1.25)
    h3_style.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.LEFT
    h3_style.paragraph_format.line_spacing = 1
    h3_style.paragraph_format.space_before = Pt(0)
    h3_style.paragraph_format.space_after = Pt(0)
    h3_style.left_indent = Mm(5)
    h3_style.right_indent = Mm(3)

    # Заголовки таблиц и рисунков
    caption_style = create_or_get_style('GostCaption')
    caption_style.font.name = 'Times New Roman'
    caption_style.font.size = Pt(14)
    caption_style.paragraph_format.line_spacing = 1.5
    caption_style.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.CENTER
    caption_style.paragraph_format.first_line_indent = Pt(0)
    caption_style.paragraph_format.space_before = Pt(0)
    caption_style.paragraph_format.space_after = Pt(0)
    caption_style.left_indent = Mm(5)
    caption_style.right_indent = Mm(3)

def delete_paragraph(paragraph):
    p = paragraph._element
    p.getparent().remove(p)
    paragraph._p = paragraph._element = None

def add_empty_lines(doc, count=2):
    """Добавляет пустые абзацы для отступов между элементами"""
    for _ in range(count):
        doc.add_paragraph(style='GostEmptyLine')

def process_inline_elements(paragraph, elem):
    """Обрабатывает текст и вложенные теги внутри абзаца"""
    if elem.text:
        paragraph.add_run(elem.text)
    
    for child in elem:        
        if child.tail:
            paragraph.add_run(child.tail)

def process_list(doc, list_elem, depth=0):
    """Рекурсивная обработка списков (маркированных и нумерованных)"""
    is_ordered = (list_elem.tag == 'ol')
    items = list_elem.findall('li')
    
    for idx, li in enumerate(items):
        p = doc.add_paragraph(style='GostOrdered' if is_ordered else 'GostBullet')

        li.text = li.text[0].lower() + li.text[1:]
        if idx == len(items) - 1:
            if not li.text.endswith("."):
                li.text += "."
        elif not li.text.endswith(";"):
            li.text += ";"

        process_inline_elements(p, li)
        
        # Поиск вложенных списков
        for child in li:
            if child.tag in ['ul', 'ol']:
                process_list(doc, child, depth + 1)

def apply_table_grid_style(table, doc):
    """Пытается задать таблице стиль с рамками (сеткой) с учетом локализации Word."""
    possible_styles = ['Сетка таблицы', 'Table Grid', 'TableGrid', 'Обычная таблица', 'Normal Table']
    for style_name in possible_styles:
        try:
            table.style = style_name
            return
        except KeyError:
            continue

def indent_table(table, left_indent, right_indent, weights):
    # Convert to twips (1 inch = 1440 twips)
    left_twips = left_indent/635
    right_twips = right_indent/635
    # Access the table properties (tblPr)
    tbl_pr = table._element.xpath('w:tblPr')[0]
    
    # Create or find the table indent element (tblInd)
    tbl_ind = OxmlElement('w:tblInd')
    tbl_ind.set(qn('w:w'), str(left_twips))
    tbl_ind.set(qn('w:type'), 'dxa')
    
    tbl_pr.append(tbl_ind)

    total_width = Cm(17.5) - left_twips - right_twips
    total_weights = sum(weights)
    col_width = total_width / total_weights

    table.width = total_width
    back = 0
    for col_id, col in enumerate(table.columns):
        col.width = int(col_width*weights[col_id])
        back += col.width

    for row in table.rows:
        back = 0
        for col_id, cell in enumerate(row.cells):
            cell.width = col_width*weights[col_id]
            back += cell.width

def parse_xml_to_docx(xml_file: str, input_docx_file: str, output_docx_file: str):
    tree = ET.parse(xml_file)
    root = tree.getroot()
    
    try:
        doc = Document(input_docx_file)
    except Exception:
        doc = Document()
    
    setup_styles(doc)

    table_count = 1
    image_count = 1

    for sec_idx, section in enumerate(root.findall('section')):
        if sec_idx > 0:
            doc.add_page_break()
        
        is_first_in_section = True  # Флаг начала страницы/раздела
        is_appendix = True if section.get("is_appendix") else False
        
        if is_appendix:
            image_count = 1
            
        for elem in section:
            tag = elem.tag

            # ОБРАБОТКА ЗАГОЛОВКОВ
            if re.match(r'h\d', tag):
                # Добавляем отступ ПЕРЕД заголовком только если это НЕ начало страницы
                # и если перед ним не было другого заголовка
                if not is_first_in_section:
                    add_empty_lines(doc, 2)
                
                if tag == 'h1':
                    doc.add_paragraph(elem.get('text'), style='GostHeading1')
                elif tag == 'h2':
                    doc.add_paragraph(elem.get('text'), style='GostHeading2')
                elif tag == 'h3':
                    doc.add_paragraph(elem.get('text'), style='GostHeading3')
                
                if tag != "h2": 
                    add_empty_lines(doc, 2)

            # ОБРАБОТКА АБЗАЦЕВ
            elif tag == 'p':
                p = doc.add_paragraph(style='GostMainText')
                process_inline_elements(p, elem)

            # ОБРАБОТКА СПИСКОВ
            elif tag in ['ul', 'ol']:
                process_list(doc, elem)

            # ОБРАБОТКА ИЗОБРАЖЕНИЙ
            elif tag == 'image':
                if not is_first_in_section:
                    add_empty_lines(doc, 1)
                
                p_img = doc.add_paragraph(style='GostCaption')
                p_img.alignment = WD_ALIGN_PARAGRAPH.CENTER
                if os.path.exists(elem.get('src')):
                    if USE_IMAGE_BORDER:
                        image = Image.open(elem.get('src'))
                        twips_per_pixel = int(IMAGE_WIDTH/image.width)
                        bordered_image = ImageOps.expand(image, border=IMAGE_BORDER_WIDTH//twips_per_pixel, fill='black')
                        bordered_image.save(TEMP_IMG)
                        p_img.add_run().add_picture(TEMP_IMG, width=Cm(14))
                        os.remove(TEMP_IMG)
                    else:
                        p_img.add_run().add_picture(elem.get('src'), width=Cm(14))
                else:
                    p_img.add_run(f"[{elem.get('src')}]").bold = True
                
                p_title = doc.add_paragraph(f"{elem.get('title')}", style='GostCaption')
                p_title.alignment = WD_ALIGN_PARAGRAPH.CENTER
                
                add_empty_lines(doc, 1)
                image_count += 1

            # ОБРАБОТКА ТАБЛИЦ
            elif tag == 'table':
                if not is_first_in_section:
                    add_empty_lines(doc, 1)
                
                title = elem.get('title')
                p_title = doc.add_paragraph(f"Таблица {table_count} – {title}", style='GostCaption')
                
                rows = elem.findall('tr')
                if rows:
                    cols_count = max(len(row.findall('th') + row.findall('td')) for row in rows)
                    table = doc.add_table(rows=len(rows), cols=cols_count)
                    
                    apply_table_grid_style(table, doc)
                    
                    weights = []
                    for r_idx, row_el in enumerate(rows):
                        tr = table.rows[r_idx]
                        tr.height_rule = WD_ROW_HEIGHT_RULE.AT_LEAST
                        tr.height = Mm(15) if r_idx == 0 else Mm(8)
                        
                        cells = row_el.findall('th') + row_el.findall('td')
                        for c_idx, cell_el in enumerate(cells):
                            tc = tr.cells[c_idx]
                            
                            tc.text = "" 
                            p_cell = tc.paragraphs[0]
                            p_cell.alignment = WD_ALIGN_PARAGRAPH.LEFT
                            
                            if cell_el.tag == "th":
                                weights.append(int(cell_el.get("weight", 1)))

                            run = p_cell.add_run(cell_el.text if cell_el.text else "")
                            run.font.name = 'Times New Roman'
                            run.font.size = Pt(12)

                    indent_table(table, Mm(5), Mm(3), weights)
                add_empty_lines(doc, 1)
                table_count += 1

            # ОБРАБОТКА ФОРМУЛ
            elif tag == 'formula':
                if not is_first_in_section:
                    add_empty_lines(doc, 2)
                
                table = doc.add_table(rows=1, cols=3)
                table.autofit = False
                table.columns[0].width = Cm(2)
                table.columns[1].width = Cm(13)
                table.columns[2].width = Cm(2)
                
                mid_p = table.cell(0, 1).paragraphs[0]
                mid_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
                run_f = mid_p.add_run(elem.get('text', ''))
                run_f.font.name = 'Times New Roman'
                run_f.font.size = Pt(14)
                
                right_p = table.cell(0, 2).paragraphs[0]
                right_p.alignment = WD_ALIGN_PARAGRAPH.RIGHT
                run_n = right_p.add_run(f"({elem.get('number', '')})")
                run_n.font.name = 'Times New Roman'
                run_n.font.size = Pt(14)

                add_empty_lines(doc, 2)
            
            # Как только мы добавили хотя бы один элемент в `<section>`, 
            # мы больше не находимся в начале страницы
            is_first_in_section = False

    doc.save(output_docx_file)
    print(f"Файл {output_docx_file} успешно создан!")

parse_xml_to_docx(TEMPALTE_XML, TEMPLATE, OUTPUT_DOCX)
