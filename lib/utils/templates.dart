import 'package:intl/intl.dart';

class DocTemplate {
  const DocTemplate(this.name, this.icon, this.description, this.body);
  final String name;

  /// Material icon code point (resolved in the UI).
  final String icon;
  final String description;
  final String body;

  /// Title (from the first "# " heading) and body without that heading.
  (String, String) split(DateTime now) {
    final r = render(now);
    final m = RegExp(r'^# (.+)\n').firstMatch(r);
    if (m == null) return (body.isEmpty ? '' : name, r);
    return (m.group(1)!.trim(), r.substring(m.end).trimLeft());
  }

  String render(DateTime now) => body
      .replaceAll('{date}', DateFormat('EEEE, d MMMM yyyy').format(now))
      .replaceAll('{time}', DateFormat('h:mm a').format(now));
}

const docTemplates = <DocTemplate>[
  DocTemplate('Blank document', 'blank', 'Start from an empty page', ''),
  DocTemplate('Meeting minutes', 'meeting', 'Agenda, decisions and action items', '''# Meeting Minutes
**Date:** {date}  
**Time:** {time}  
**Location:**  
**Attendees:**  

## Agenda
1. 
2. 
3. 

## Discussion
- 

## Decisions
- 

## Action items
| Task | Owner | Due |
|---|---|---|
|  |  |  |

## Next meeting
'''),
  DocTemplate('Lecture notes (Cornell)', 'lecture', 'Cues, notes and summary', '''# Lecture Notes
**Subject:**  
**Topic:**  
**Date:** {date}

## Key questions / cues
- 

## Notes
- 

## Summary
'''),
  DocTemplate('Project plan', 'project', 'Goals, milestones, risks', '''# Project Plan
**Project:**  
**Owner:**  
**Start date:** {date}

## Goal

## Scope
- In scope:
- Out of scope:

## Milestones
| Milestone | Date | Status |
|---|---|---|
|  |  | Not started |

## Tasks
- [ ] 
- [ ] 

## Risks
- 

## Budget
'''),
  DocTemplate('Daily journal', 'journal', 'Gratitude, highlights, reflections', '''# Journal — {date}

## Today I'm grateful for
1. 
2. 
3. 

## Highlights

## What I learned

## Tomorrow's priorities
- [ ] 
- [ ] 
'''),
  DocTemplate('Weekly planner', 'planner', 'Plan the week day by day', '''# Weekly Planner
**Week of:** {date}

## Top goals
- [ ] 
- [ ] 

## Monday
- 
## Tuesday
- 
## Wednesday
- 
## Thursday
- 
## Friday
- 
## Saturday
- 
## Sunday
- 

## Notes
'''),
  DocTemplate('Invoice / Quotation', 'invoice', 'Bill a client professionally', '''# INVOICE
**Invoice #:** 001  
**Date:** {date}  
**Bill to:**  
**From:**  

| Item | Qty | Rate | Amount |
|---|---|---|---|
|  | 1 |  |  |
|  |  |  |  |

**Subtotal:**  
**Tax:**  
**Total:**  

---
Payment details:  
Thank you for your business!
'''),
  DocTemplate('Formal letter / Application', 'letter', 'Leave, job or official letter', '''{date}

To,  
The Manager,  
[Company / Institution],  
[City]

**Subject: [Write the subject here]**

Respected Sir/Madam,

I am writing to ...

Thank you for your time and consideration.

Yours sincerely,  
[Your name]  
[Phone] · [Email]
'''),
  DocTemplate('Resume / CV', 'resume', 'One-page professional CV', '''# Your Name
Flutter Developer · City, Country  
Phone · Email · LinkedIn · GitHub

## Summary
Results-driven developer with ...

## Skills
- Flutter, Dart, Firebase, REST APIs
- 

## Experience
### Job title — Company
*2023 – Present*
- Achievement with a number
- 

## Projects
- **Project name** — what it does, tech used

## Education
### Degree — University
*Year*
'''),
  DocTemplate('Recipe', 'recipe', 'Ingredients and steps', '''# Recipe name
**Serves:**  · **Prep:**  · **Cook:**  

## Ingredients
- [ ] 
- [ ] 

## Steps
1. 
2. 

## Notes
'''),
  DocTemplate('Book summary', 'book', 'Key ideas and quotes', '''# Book title
**Author:**  
**Finished:** {date}  
**Rating:** ★★★★☆

## Big idea

## Key takeaways
1. 
2. 
3. 

## Favourite quotes
> 

## How I'll apply it
'''),
  DocTemplate('Shopping list', 'shopping', 'Groceries and errands', '''# Shopping list — {date}

## Groceries
- [ ] Milk
- [ ] Bread
- [ ] Eggs

## Household
- [ ] 

## Budget
'''),
];
