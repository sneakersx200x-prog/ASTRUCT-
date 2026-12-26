// The aggregate module's writers, one per key.
//
// The nominal maximum size and the code's aggregate type were written from four
// places - the aggregate screen, the iso sheet, the settings screen and the
// cover card - and the cover card kept its own copy of both under `cover/`, so
// the type set on the aggregate screen never reached the cover requirement the
// fire table computes, and the size typed on the cover card never reached the
// aggregate checks. Two homes, two answers, and both screens certain.
//
// There is one home: `aggregate/nominalMaxMm` with `aggregate/sizeConfirmed`,
// and `aggregate/kind` with `aggregate/kindConfirmed`. The market name is a
// label beside the kind, not a second type: it suggests a kind and the
// engineer confirms one.
//
// Each function writes what its name says and nothing else. A picker that was
// opened and closed without an edit writes nothing: a confirmation is the
// engineer's, and the app does not hand it to him by opening a sheet.

import 'aggregate_engine.dart';
import 'app_state.dart';
import 'cover_inputs.dart';

/// The nominal maximum size the engineer typed, and that he typed it.
void writeAggregateSize(double mm) {
  final a = AppState.instance;
  a.touch('aggregate', 'nominalMaxMm', mm);
  a.touch('aggregate', 'sizeConfirmed', 'true');
}

/// The code's aggregate type, confirmed by the engineer.
void writeAggregateKind(AggregateType kind) {
  final a = AppState.instance;
  a.touch('aggregate', 'kind', kind.name);
  a.touch('aggregate', 'kindConfirmed', 'true');
}

/// The market name the engineer buys, and the kind it suggests.
///
/// The suggestion is not a confirmation: the same market name comes out of more
/// than one rock, so the kind is stored as unconfirmed and the aggregate screen
/// says so until the quarry's report is read.
void writeAggregateMarket(MarketAggregate market) {
  final a = AppState.instance;
  a.touch('aggregate', 'market', market.name);
  a.touch('aggregate', 'kind', market.suggested.name);
  a.touch('aggregate', 'kindConfirmed', 'false');
}

/// What the iso picker writes when it closes, and the keys it wrote.
///
/// Only what changed: the picker opens on the project's size and market, and a
/// size that was not touched is not a size the engineer entered. Before this,
/// pressing the picker's button confirmed the default it opened on.
Set<String> writeAggregateIso({
  required double sizeMm,
  required MarketAggregate market,
}) {
  final a = AppState.instance;
  final written = <String>{};

  final heldSize = a.project
      ?.value<num>('aggregate', 'nominalMaxMm')
      ?.toDouble();
  if (heldSize != sizeMm) {
    writeAggregateSize(sizeMm);
    written.add('nominalMaxMm');
  }

  final heldMarket = a.project?.value<String>('aggregate', 'market');
  if (heldMarket != market.name) {
    writeAggregateMarket(market);
    written.add('market');
  }

  return written;
}
