// GENERATED registry of every storage key the app reads or writes.
//
// One entry per (module, key) pair found in lib/. A key that is not here
// is not a storage key: the parity test refuses a literal key that is
// missing from this list, so a new key has to be declared once, here,
// with its module, and both the writer and the reader take it from the
// same constant.
//
// The inventory is kept honest by test/state/storage_key_registry_test.dart: it
// fails when a call site names a pair that is not here, and when a key here
// loses its writer or its reader.

/// One storage key: the module it lives in and the name it is stored under.
enum StorageKey {
  beamClearSpacing('beam', 'clearSpacing'),
  beamSupportWidthMm('beam', 'supportWidthMm'),
  columnAlphaBottom('column', 'alphaBottom'),
  columnAlphaTop('column', 'alphaTop'),
  columnBaseMomentDesigned('column', 'baseMomentDesigned'),
  columnKe('column', 'ke'),
  columnsB('columns', 'b'),
  columnsFcu('columns', 'fcu'),
  columnsFramesInDirection('columns', 'framesInDirection'),
  columnsFy('columns', 'fy'),
  columnsH('columns', 'h'),
  columnsInput('columns', 'input'),
  coverAggregateSize('cover', 'aggregateSize'),
  coverAggregate('cover', 'aggregate'),
  coverBeam('cover', 'beam'),
  coverBeamPlaster('cover', 'beamPlaster'),
  coverBeamSupport('cover', 'beamSupport'),
  coverColumn('cover', 'column'),
  coverColumnPlaster('cover', 'columnPlaster'),
  coverCrackSection('cover', 'crackSection'),
  coverDurability('cover', 'durability'),
  coverDurabilityCondition('cover', 'durabilityCondition'),
  coverExposure('cover', 'exposure'),
  coverFireHours('cover', 'fireHours'),
  coverFootingPlaster('cover', 'footingPlaster'),
  coverPrestressed('cover', 'prestressed'),
  coverSlab('cover', 'slab'),
  coverSlabPlaster('cover', 'slabPlaster'),
  footingsAggregate('footings', 'aggregate'),
  footingsConcreteDensity('footings', 'concreteDensity'),
  footingsCover('footings', 'cover'),
  footingsFcu('footings', 'fcu'),
  footingsFoundingDepth('footings', 'foundingDepth'),
  footingsFy('footings', 'fy'),
  /// Legacy: moved to soil/bearing when the file is opened
  /// (Project._moveLegacySoilKeys). Kept in the registry so the migration
  /// names its own source key instead of spelling it again.
  footingsQAllow('footings', 'qAllow'),
  footingsServiceRatio('footings', 'serviceRatio'),
  footingsServiceRatioOverride('footings', 'serviceRatioOverride'),
  /// Legacy: moved to soil/unitWeight when the file is opened.
  footingsSoilDensity('footings', 'soilDensity'),
  frameStiffness('frame', 'stiffness'),
  geotechFoundingDepth('geotech', 'foundingDepth'),
  geotechGroundLevel('geotech', 'groundLevel'),
  geotechGwt('geotech', 'gwt'),
  geotechLayers('geotech', 'layers'),
  geotechSoilKind('geotech', 'soilKind'),
  loadsExtra('loads', 'extra'),
  loadsFinishes('loads', 'finishes'),
  loadsGConc('loads', 'gConc'),
  loadsLive('loads', 'live'),
  loadsPartitions('loads', 'partitions'),
  loadsPlaster('loads', 'plaster'),
  loadsRoofFinishes('loads', 'roofFinishes'),
  loadsRoofLive('loads', 'roofLive'),
  loadsWallHeightM('loads', 'wallHeightM'),
  loadsWallKnm2('loads', 'wallKnm2'),
  materialsBrickWastePercent('materials', 'brickWastePercent'),
  materialsExternalBrick('materials', 'externalBrick'),
  materialsExternalThicknessMm('materials', 'externalThicknessMm'),
  materialsFloorMortarThicknessMm('materials', 'floorMortarThicknessMm'),
  materialsInternalBrick('materials', 'internalBrick'),
  materialsInternalThicknessMm('materials', 'internalThicknessMm'),
  materialsInternalWallLengthPerM2('materials', 'internalWallLengthPerM2'),
  materialsMasonryMortar('materials', 'masonryMortar'),
  materialsMix('materials', 'mix'),
  materialsOpeningsPercent('materials', 'openingsPercent'),
  materialsPlasterMortar('materials', 'plasterMortar'),
  materialsPlasterThicknessMm('materials', 'plasterThicknessMm'),
  materialsSandFillThicknessMm('materials', 'sandFillThicknessMm'),
  materialsWallHeightM('materials', 'wallHeightM'),
  metaClient('meta', 'client'),
  metaMaterialsSeen('meta', 'materialsSeen'),
  modelBeamWidthM('model', 'beamWidthM'),
  modelBeams('model', 'beams'),
  modelBraceConditions('model', 'braceConditions'),
  modelColumnBraceX('model', 'columnBraceX'),
  modelColumnBraceY('model', 'columnBraceY'),
  modelColumnEndCase('model', 'columnEndCase'),
  modelColumnSideM('model', 'columnSideM'),
  modelColumns('model', 'columns'),
  modelFloors('model', 'floors'),
  modelRoofTanSlope('model', 'roofTanSlope'),
  modelSlabOnGround('model', 'slabOnGround'),
  modelSlabThicknessM('model', 'slabThicknessM'),
  modelStairI('model', 'stairI'),
  modelStairJ('model', 'stairJ'),
  modelStoreyHeightM('model', 'storeyHeightM'),
  modelStoreyHeights('model', 'storeyHeights'),
  modelXSpans('model', 'xSpans'),
  modelYSpans('model', 'ySpans'),
  pileCapAggregate('pileCap', 'aggregate'),
  pileCapPs('pileCap', 'ps'),
  pileCapPileCount('pileCap', 'pileCount'),
  pileCapThickness('pileCap', 'thickness'),
  planItems('plan', 'items'),
  seismicFramesInDirection('seismic', 'framesInDirection'),
  seismicInput('seismic', 'input'),
  slabBarDia('slab', 'barDia'),
  slabConcP('slab', 'concP'),
  slabConcT1('slab', 'concT1'),
  slabConcT2('slab', 'concT2'),
  slabContinuity('slab', 'continuity'),
  slabCover('slab', 'cover'),
  slabFcu('slab', 'fcu'),
  slabFy('slab', 'fy'),
  slabLongContinuity('slab', 'longContinuity'),
  slabOtherSpanM('slab', 'otherSpanM'),
  slabShortContinuity('slab', 'shortContinuity'),
  slabSpanM('slab', 'spanM'),
  slabSupport('slab', 'support'),
  slabSustainedLiveFraction('slab', 'sustainedLiveFraction'),
  slabTensionZoneEnd('slab', 'tensionZoneEnd'),
  slabThickness('slab', 'thickness'),
  slabType('slab', 'type'),
  slabWDead('slab', 'wDead'),
  slabWLive('slab', 'wLive'),
  slabWu('slab', 'wu'),
  slabZeta1('slab', 'zeta1'),
  slabZeta2('slab', 'zeta2'),
  soilBearing('soil', 'bearing'),
  soilFoundingDepth('soil', 'foundingDepth'),
  soilUnitWeight('soil', 'unitWeight'),
  stairLandingSupport('stair', 'landingSupport'),
  tieBeamsCover('tieBeams', 'cover'),
  tieBeamsDepth('tieBeams', 'depth'),
  tieBeamsFcu('tieBeams', 'fcu'),
  tieBeamsFy('tieBeams', 'fy'),
  tieBeamsWidth('tieBeams', 'width'),
  wallsCbd('walls', 'cbd'),
  wallsDc('walls', 'dc'),
  wallsDesign('walls', 'design'),
  wallsHorizontalBarMm('walls', 'horizontalBarMm'),
  wallsHorizontalSpacingMm('walls', 'horizontalSpacingMm'),
  wallsKa('walls', 'ka'),
  wallsLoads('walls', 'loads'),
  wallsOpenings('walls', 'openings'),
  wallsRhoPct('walls', 'rhoPct'),
  wallsRows('walls', 'rows'),
  wallsVerticalBarMm('walls', 'verticalBarMm'),
  wallsVerticalSpacingMm('walls', 'verticalSpacingMm'),
  windInput('wind', 'input'),  pileCapBottomBar('pileCap', 'bottomBar'),
  pileCapColumn('pileCap', 'column'),
  pileCapCover('pileCap', 'cover'),
  pileCapFcu('pileCap', 'fcu'),
  pileCapFy('pileCap', 'fy'),
  pileCapLength('pileCap', 'length'),
  pileCapPileCapacity('pileCap', 'pileCapacity'),
  pileCapPileDia('pileCap', 'pileDia'),
  pileCapPu('pileCap', 'pu'),
  pileCapWidth('pileCap', 'width'),
  slabRibDepthMm('slab', 'ribDepthMm'),
  slabRibSpacingMm('slab', 'ribSpacingMm'),
  slabRibWidthMm('slab', 'ribWidthMm'),
  slabToppingMm('slab', 'toppingMm'),

  slabToppingBarMm('slab', 'toppingBarMm'),
  costPriceConcreteM3('cost', 'price_concrete_m3'),
  costPriceSteelT('cost', 'price_steel_t'),
  costPriceCementBag('cost', 'price_cement_bag'),
  costPriceSandM3('cost', 'price_sand_m3'),
  costPriceGravelM3('cost', 'price_gravel_m3'),
  costPriceBrickPcs('cost', 'price_brick_pcs'),

  ;

  const StorageKey(this.module, this.storedAs);

  /// The module (the project's map) the key lives in.
  final String module;

  /// The name the value is stored under inside [module]. Not called `name`:
  /// [Enum] already has one, and that one is the Dart identifier.
  final String storedAs;

  /// The key for a module and a name, or null when the pair is not
  /// declared. A reader that cannot find its key here is reading a name
  /// nobody declared.
  static StorageKey? of(String module, String storedAs) {
    for (final StorageKey k in StorageKey.values) {
      if (k.module == module && k.storedAs == storedAs) return k;
    }
    return null;
  }
}
