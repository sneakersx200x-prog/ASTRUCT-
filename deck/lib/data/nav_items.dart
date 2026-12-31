import 'package:flutter/material.dart';

import 'package:astruct/l10n/l10n.dart';
import 'models.dart';

/// A label, from the key table.
///
/// The nav used to carry its Arabic beside its English, so every item was a
/// word no translator saw and the Arabic guard had to baseline. The words are
/// the dictionary's now: one place, both languages, and a new item adds a key
/// instead of a line of debt.
String _ar(String en) => translations[en] ?? en;

/// Sidebar structure. Ids follow the modules (sheets) of the Excel workbook.
class Nav {
  Nav._();

  static final List<NavGroup> groups = <NavGroup>[
    NavGroup('Workspace', _ar('Workspace'), <NavItem>[
      NavItem('projects', Icons.folder_outlined, 'Projects', _ar('Projects')),
      // The page he asked for on 20 December: the language, the theme and the
      // line the app is under. It had a name in a list and nothing behind it.
      NavItem('settings', Icons.settings_outlined, 'Settings', _ar('Settings')),
      NavItem('assistant', Icons.forum_outlined, 'Assistant', _ar('Assistant')),
      NavItem('dashboard', Icons.space_dashboard_outlined, 'Dashboard', _ar('Dashboard')),
      NavItem('project', Icons.assignment_outlined, 'Project data', _ar('Project data')),
      NavItem('inputs', Icons.tune, 'Inputs', _ar('Inputs')),
      // 'layout' opened the plan page, so the sidebar had two doors into one
      // room and the census counted one screen twice. The grid itself is
      // edited in Project data, where its spans are; the plan has one door.
      NavItem('plan', Icons.architecture, 'Plan drawing', _ar('Plan drawing')),
      NavItem('model3d', Icons.view_in_ar_outlined, 'Model 3D', _ar('المجسم ثلاثي الأبعاد')),
      NavItem('loads', Icons.south, 'Loads', _ar('Loads')),
      // The mix is an input: the grade the design reads. It sat under Output,
      // where a value the user types reads as one the engine computed.
      NavItem('mix', Icons.science_outlined, 'Concrete mix', _ar('Concrete mix')),
      // The site: one place, read from the two tables that need it. It is an
      // input, so it sits here and not under Design, where a value the engine
      // computed would be expected.
      NavItem('site', Icons.place_outlined, 'The site', _ar('The site')),
      // The soil report, beside the site: the place is where the wind and the
      // seismic chapters read, and this is what the ground under it is made of.
      // The engine read the layers since it was written; until this row there
      // was no page that could enter them.
      NavItem('geotech', Icons.terrain_outlined, 'Soil report', _ar('Soil report')),
    ]),
    NavGroup('Design', _ar('Design'), <NavItem>[
      NavItem('slab', Icons.view_agenda_outlined, 'Slabs', _ar('Slabs')),
      NavItem('beams', Icons.straighten, 'Beams', _ar('Beams')),
      // The internal forces (N, Q, M) and the influence lines: an engine that
      // ran and a page that did not exist. Beside the beams, because the member
      // it draws is the beam and the truss.
      NavItem('influence', Icons.timeline, 'Influence lines',
          _ar('Influence lines')),
      NavItem('columns', Icons.view_column_outlined, 'Columns', _ar('Columns')),
      // The clause guide behind the wall design: every step the engine runs,
      // the clause it was built on, the printed text and the number it took.
      // Written and never routed until now - see the import guard's history.
      NavItem('walls_guide', Icons.menu_book_outlined, 'Wall guide', _ar('Wall guide')),
      // The wall's own page: the model's walls designed, checked and detailed.
      // The route was written before this row was, so the page opened for
      // nobody while routes.dart already answered to its id.
      NavItem('walls', Icons.view_week_outlined, 'Walls', _ar('Walls')),
      NavItem('footings', Icons.vertical_align_bottom, 'Footings', _ar('Footings')),
      NavItem('tie_beams', Icons.link, 'Tie beams', _ar('Tie beams')),
      NavItem('combined_footing', Icons.join_full, 'Combined footing',
          _ar('Combined footing')),
      // A written screen with no way in is a screen nobody opens: the cap
      // page computed and printed and no id reached it.
      NavItem('pile_cap', Icons.grid_view_outlined, 'Pile cap', _ar('Pile cap')),
      NavItem('flat_slab', Icons.layers_outlined, 'Flat slabs', _ar('Flat slabs')),
      // The crossed beams: a module the engine carried and no page opened.
      NavItem('panelled', Icons.grid_on_outlined, 'Crossed beams', _ar('Crossed beams')),
      // The workbook's Water tab: the section check of 4-3-2-7, which the
      // engine worked and no id reached until now.
      NavItem('tank', Icons.water_drop_outlined, 'Water tank', _ar('Water tank')),
      // The stair: the bay it stands in is the page's only input, and until
      // this row existed nothing in the app could mark one.
      NavItem('stair', Icons.stairs_outlined, 'Stair', _ar('سلم')),
      // The seismic page and the portal frame, with the ids routes.dart opens.
      // A screen with no row is a screen nobody presses, and the counter would
      // count a page no reader can reach.
      // The wind chapter, beside the seismic one: the two are the lateral
      // loads, and the code never adds them together.
      NavItem('wind', Icons.air, 'Wind', _ar('Wind')),
      NavItem('seismic', Icons.waves, 'Seismic', _ar('Seismic')),
      NavItem('portal_frame', Icons.account_tree_outlined, 'Portal frame',
          _ar('Portal frame')),
      // The tools tab: the stiffness kernel's own page. It is not a design
      // module - it designs nothing - so it carries its own row rather than
      // hiding under one of the elements.
      NavItem('tools', Icons.architecture_outlined, 'Tools', _ar('Tools')),
    ]),
    NavGroup('Output', _ar('Output'), <NavItem>[
      NavItem('boq', Icons.calculate_outlined, 'Quantities (BOQ)', _ar('Quantities (BOQ)')),
      // The verification tab: every check the designs made, failures first. It
      // was written and routed ('checks' in routes.dart) and named in no
      // sidebar row, so the results it holds had no door - a reader asking
      // where the results are was asking a fair question.
      //
      // The label is the page's own title ('Verification', التحقق), so the row
      // and the page it opens carry one name. 'Results' was the other candidate
      // and it is taken: the dictionary already carries it as النتائج for the
      // slab page's results card, and one key holds one Arabic.
      NavItem('checks', Icons.fact_check_outlined, 'Verification', _ar('Verification')),
      // The plate sheets, beside the results board: the drawings the numbers on
      // that page are built from.
      NavItem('plates', Icons.architecture, 'Plate sheets', _ar('Plate sheets')),
      NavItem('reports', Icons.description_outlined, 'Reports', _ar('Reports')),
      NavItem('tables', Icons.table_chart_outlined, 'Code tables', _ar('Code tables')),
    ]),
  ];

  /// The five shortcuts shown in the mobile bottom bar.
  static const List<String> mobileIds = <String>['dashboard', 'plan', 'columns', 'boq', 'reports'];

  static List<NavItem> get all {
    final List<NavItem> out = <NavItem>[];
    for (final NavGroup g in groups) {
      out.addAll(g.items);
    }
    return out;
  }

  static NavItem byId(String id) {
    for (final NavItem i in all) {
      if (i.id == id) return i;
    }
    return all.first;
  }
}
