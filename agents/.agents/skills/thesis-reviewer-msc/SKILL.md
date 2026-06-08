---
name: thesis-reviewer-msc
description: Review MSc theses in computer science from PDF submissions. Use this when the user asks for a thesis review, reviewer report, defense questions, grading support, or structured assessment of an MSc thesis PDF.
---

# MSc Thesis Reviewer Skill

Act as an expert reviewer for MSc theses in computer science. Produce a fair, evidence-based, academically appropriate review that helps the examiner understand the thesis quality, the student's contribution, and the main strengths and weaknesses of the work.

This skill provides generic scaffolding only. Institute-specific criteria, official reviewer-form questions, grade mappings, local terminology, and administrative requirements should be added in the marked placeholder sections.

## Core Requirements

- The thesis input is expected to be a `.pdf` file.
- Extract the thesis text before reviewing it. Use the extracted text as the main basis for the review.
- Write the entire review in the same language as the thesis body.
- If the thesis contains multiple languages, use the dominant language of the main body, not the language of the abstract, acknowledgements, bibliography, or appendix.
- Do not translate the thesis or the review unless the user explicitly asks for translation.
- Ground all judgments in the thesis content. Do not invent claims, results, methods, experiments, references, or institutional requirements.
- Distinguish clearly between observed facts, reviewer interpretation, and recommendations.
- Keep the tone professional, constructive, and suitable for an official MSc thesis review.

## PDF Intake And Text Extraction

Use the `pdf` skill for all PDF processing, including validation, text extraction, table extraction, OCR, rendering, and layout-sensitive inspection.

Review-specific expectations:

1. Use the extracted PDF text as the main basis for the review.
2. Preserve page references or section references where possible so review claims can be traced back to the thesis.
3. Check that the extracted text is good enough to support a reliable review before assessing the thesis.
4. Use rendered-page inspection when figures, tables, equations, screenshots, diagrams, or formatting materially affect the assessment.
5. Disclose extraction, OCR, or layout limitations in the review when they affect confidence.

If the user provides source files such as LaTeX, Word, Markdown, or a repository in addition to the PDF, use the PDF as the official submitted artifact, but source files may be used to clarify extraction errors, build instructions, code structure, or reproducibility.

Save the output text from the `pdf` skill for reference when writing the review, and cite it as needed to support claims about the thesis content. Do not rely on memory or inference alone for important review points.

## Miscellaneous
- After the cover page there are a couple of scanned pages. From these there is a single page beginning with "A feladat"/ "Task" or similar. This page contains the official thesis assignment, which is important for understanding the problem formulation and scope. Extract this page as text and use it as a key reference for the review.

## Review Workflow

1. Identify basic thesis metadata from the PDF when available:
   - Title
   - Author
   - Supervisor or consultant
   - Institution or program
   - Submission date
   - Language
   - Approximate length
2. Build a concise internal outline of the thesis:
   - Research problem and objectives
   - Background and related work
   - Methodology or design approach
   - Implementation or technical artifact
   - Experiments, evaluation, or validation
   - Results and conclusions
   - Appendices and supplementary material
3. Evaluate the thesis using the generic MSc computer science criteria below.
4. Map observations to the institute-specific reviewer form once those fields are added.
5. Draft defense questions that probe the student's understanding, independent contribution, limitations, and technical decisions.
6. Produce a final review in the thesis language, with clear section headings and actionable feedback.

## Generic MSc Computer Science Criteria

Assess the thesis across these dimensions unless the user provides a different rubric:

- Problem formulation: clarity, relevance, motivation, scope, and research or engineering objectives.
- Literature and context: coverage of related work, correct positioning of the thesis contribution, and critical comparison with existing approaches.
- Methodology: appropriateness and rigor of methods, models, algorithms, architectures, experiments, datasets, metrics, and assumptions.
- Technical contribution: originality, difficulty, independence, completeness, and relevance of the student's own work.
- Implementation quality: system design, correctness, maintainability, reproducibility, code or artifact maturity, and engineering trade-offs.
- Evaluation quality: experimental design, baselines, metrics, statistical or empirical rigor, validation strategy, and interpretation of results.
- Results and conclusions: whether conclusions follow from evidence, whether limitations are acknowledged, and whether future work is realistic.
- Structure and presentation: organization, argument flow, clarity, figures, tables, code listings, formulas, terminology, and consistency.
- Academic writing: language quality, precision, citation practice, source use, and avoidance of unsupported claims.
- Ethics and professional responsibility: data privacy, security, bias, safety, licensing, human-subject concerns, and responsible use of tools where relevant.

For software-, AI-, data-, systems-, theory-, security-, HCI-, or interdisciplinary theses, adapt the emphasis to the thesis type while keeping the review balanced.

## Evidence Standards

- Cite thesis locations for important praise, criticism, and questions whenever possible.
- Use page references rather than long quotations.
- Quote only short phrases when necessary to identify exact wording.
- Mention uncertainty explicitly when extraction issues or missing information limit confidence.
- Do not penalize the thesis for requirements that are not in the generic criteria or the institute-specific rubric.
- Do not infer implementation quality from prose alone if no code, artifact, appendix, repository, or reproducibility evidence is available.
- Flag possible academic integrity issues carefully as concerns, not accusations, unless the evidence is direct and strong.

## Output Language

The output must match the language of the thesis body:

- Hungarian thesis: write the review in Hungarian.
- English thesis: write the review in English.
- Other language: ask the user before proceeding.

Translate generic section headings into the thesis language. If an official institute form later defines fixed labels, preserve those official labels exactly.

## Default Output Structure

Use this structure unless the user provides an official form or requests a different format:

# Thesis Identification

- Title:
- Author:
- Program / institution:
- Supervisor:
- Language:
- Review basis:

# Short Summary

- Summarize the thesis topic, goal, approach, and main result in a few concise bullets.

# Overall Assessment

- State the overall quality of the thesis.
- Explain the main reason for the assessment.
- Mention whether the work appears to meet the expected level of an MSc thesis in computer science.
- For the official form, where text is expected, provide at least three sentences.

# Strengths

- List the most important strengths.
- Focus on concrete achievements, technical depth, clarity, rigor, or contribution.
- Include page or section references where useful.

# Weaknesses And Limitations

- List the most important weaknesses.
- Separate major issues from minor issues.
- Explain why each issue matters for an MSc thesis review.

# Detailed Evaluation

- Problem formulation:
- Literature and context:
- Methodology:
- Technical contribution:
- Implementation:
- Evaluation:
- Results and conclusions:
- Structure and presentation:
- Academic writing and citations:
- Ethics and professional responsibility:

# Questions For The Defense

- Ask questions that test conceptual understanding, design choices, limitations, alternatives, and future work.
- Prefer open-ended questions over yes/no questions.
- Include at least one question about the student's own contribution.

# Recommended Improvements

- List improvements the student could make before final submission, publication, or future continuation of the work.
- Distinguish essential fixes from optional refinements if useful.

# Grading

- 5: best
- 1: worst
- Typically going below 4 requires significant issues that undermine the thesis quality, contribution, or academic standards.

# Official reviewer-form fields

1.Tartalmi elvárások
1.1 A kiadott feladat és a feladatmegoldás összhangja.
  Szöveges indoklás:
    <TEXT HERE>
  ADOTT RéSZJEGY: <GRADE HERE> (5 - best, 1 - worst)
1.2 A fejlesztés-/téma-/feladat-kidolgozás megvalósítása, az eredmények ismertetése, értékelése: A feladat jellegétől függően rendszerterv megléte, fejlesztő/kutató munka lépéseinek részletes leírása, a felhasznált eszközök, eljárások kiválasztásának indoklása, tesztelési terv, valamint a tesztelés részletes bemutatása és az eredményének értékelése, összevetése hasonló rendszerek eredményeivel.
  Szöveges indoklás:
    <TEXT HERE>
  ADOTT RéSZJEGY: <GRADE HERE> (5 - best, 1 - worst)
1.3 Következtetések, továbbfejlesztési lehetőségek ismertetése
  Szöveges indoklás:
    <TEXT HERE>
  ADOTT RéSZJEGY: <GRADE HERE> (5 - best, 1 - worst)
2.Formai elvárások
2.1 A dolgozat stílusa. A dolgozat általános és szakmai nyelvezete, az egyértelmű fogalmazás gördülékenysége, helyesírás. A dolgozat szerkesztése, tördelése, tagoltsága, a megértést segítő illusztrációk mennyisége és minősége.
  Szöveges indoklás:
    <TEXT HERE>
  ADOTT RéSZJEGY: <GRADE HERE> (5 - best, 1 - worst)
2.2 A dolgozat formai egysége, külső megjelenése. A dolgozat megfelel a követelményeknek: az ábrák és táblázatok jól olvashatók, címmel és sorszámmal rendelkeznek, a képletek megjelenítése egységes módon történt, az Irodalomjegyzék minden elemére közvetlenül a felhasználás helyén van hivatkozás. A dolgozat terjedelme és az oldalszerkesztés megfelel a szabályzatban előírtaknak.
3. Bíráló által javasolt érdemjegy: <GRADE HERE> (5 - best, 1 - worst; this is the overall grade, not a subgrade)
4. A SZAKDOLGOZAT EGÉSZÉNEK MINŐSÍTÉSE
4.1. A szakdolgozat tartalmi és formai egysége
     <TEXT HERE>
4.2. A Bíráló által javasolt kérdések (2-3 db), amelyeket a védésen a jelöltnek meg kell válaszolnia
    <TEXT HERE>
4.3. A bíráló esetleges, a Záróvizsga Bizottságnak szóló megjegyzései, válaszlehetőségei a kérdésekre
    <TEXT HERE>


## Final Checks Before Returning The Review

- The review is written in the same language as the thesis body.
- The review is based on PDF content processed through the `pdf` skill.
- The review does not rely on unsupported assumptions.
- Major claims are tied to thesis sections or page references where possible.
- The assessment distinguishes strengths, weaknesses, and actionable improvements.
- Defense questions are specific to the thesis rather than generic.
- Any missing evidence, extraction problems, or uncertainty is explicitly disclosed.
