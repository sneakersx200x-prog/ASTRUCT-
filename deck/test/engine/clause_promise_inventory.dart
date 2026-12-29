// Every note in the design engines that cites a clause: a promise to the
// engineer reading the report that the clause was applied.
//
// `tested` notes are asserted by a test; the rest are debt, counted in
// specs/findings.md. A new clause-citing note that is not added here fails
// the harness, so a promise cannot be made silently.
const Set<String> kClauseNoteHashes = {
  '48e8a8f1a2f6', // footing_engine.dart - the columns have no stated ends
  // A pass on the factor with the resultant outside the kern: the sentence
  // that says the factor does not check the pressure at the toe.
  '64372cb080d3', // footing_seismic.dart
  // The reduced-area method: the sentence that names it as a method and
  // not a clause, and the pass note beside a kern-crossing result.
  '52826034eba5', // footing_engine.dart
  // The overturning limit is the project's input, not a number the clause
  // prints: the check cites the clause for the check, and the factor is
  // entered. Registered with the sentence that says so.
  'c5e4dc7308b0', // seismic_engine.dart
  '7cb6ccd36322', // seismic_engine.dart
  '3994f382387b', // seismic_engine.dart
  'bb11f0bee9b2', // slab_clause_checks.dart - item 5 of 6-2-1-2-3, bottom steel at the supports
  '0d04105e2cf4', // slab_clause_checks.dart - item 3 of 6-2-1-2-3, the curtailment
  'd66fa6c472ae', // slab_clause_checks.dart - item 2, the extension past the tension zone
  '10aa4049c261', // slab_clause_checks.dart - item 2 with 4-2-5-4-1, the clause pair
  '2cb45c96a220', // slab_clause_checks.dart - item 2, where the lap length was read
  '8f452951a778', // slab_clause_checks.dart - item 8, the smallest main bar
  '832d6f9a82f2', // slab_clause_checks.dart - item 6, the welded mesh route
  '0688f5e72c05', // slab_clause_checks.dart
  '5639feb8892e', // slab_clause_checks.dart
  '5c91da34a20a', // slab_clause_checks.dart
  '898976eb3309', // slab_clause_checks.dart
  'd149cc02ec50', // slab_clause_checks.dart
  'f924ed42fb4f', // slab_clause_checks.dart
  'a61973700806', // slab_clause_checks.dart - item 9 of 6-2-1-2-3, the top mesh
  'a1ac052df260', // seismic_engine.dart - the stability coefficient, 8-8-2-2
  '136d9e9c2424', // footing_seismic.dart
  '5b26f7bf0790', // footing_seismic.dart
  'fe8749502d28', // footing_seismic.dart
  'f49e66647114', // combined_footing_rigidity.dart
  'a3e17b62e1d9', // combined_footing_rigidity.dart
  '3c0400fc0163', // quantity_board.dart
  'e17e281cc8a0', // steel_quantities.dart
  '53235c6a25ab', // steel_quantities.dart
  '009248a3b0c6', // stair_detailing.dart
  '91e31da0c9be', // bar_schedules.dart
  '0b654cdea59e', // bar_schedules.dart
  '890303b9a2b4', // bar_schedules.dart
  '21ab97733368', // bar_schedules.dart
  '5134b99d4327', // bar_schedules.dart
  '5544164f46aa', // bar_schedules.dart
  '811e5ecbb52f', // bar_schedules.dart
  '849093fe5fc9', // bar_schedules.dart
  'ccb80a203229', // bar_schedules.dart
  'f1fac80f8904', // bar_schedules.dart
  '0096687145a6', // wall_engine.dart
  '2d915b556f75', // combination_engine.dart
  '00de04e24a72', // ribbed_slab.dart
  '01597e59cf5f', // beam_engine.dart
  '018fee5b4f59', // stair_shear.dart
  '01e5c14f3673', // seismic_engine.dart
  '028444235da4', // ribbed_slab.dart
  '049ab41ff457', // stair_shear.dart
  '073bc5525345', // wall_engine.dart
  '0791d8e443c6', // flat_slab.dart
  '0896d0eb3c82', // flat_slab.dart
  '09137e9a0941', // column_engine.dart
  '0aa98267db3f', // beam_engine.dart
  '0aed729e52ab', // portal_frame_engine.dart
  '365756f823e7', // combination_engine.dart
  '0b12efab8810', // column_seismic_detail.dart
  '0cf41233c072', // flat_slab.dart
  '2998c3acb887', // combination_engine.dart
  '0e1f57131025', // corbel_engine.dart
  '0ec2f6683283', // stair_detailing.dart
  '10736737cc5e', // seismic_engine.dart
  '1227153cf733', // stair_detailing.dart
  '12d4cd7b9706', // combined_footing_rigidity.dart
  '1461d9f0ca50', // walls_engine.dart
  '164e0198bdd1', // walls_engine.dart
  '164eb5d6af86', // beam_engine.dart
  '167fe5da1786', // panelled_beams.dart
  '16b92ca5b73b', // stair_engine.dart
  '172257b300f7', // stair_detailing.dart
  '173643dd6ade', // stair_shear.dart
  '1763c03d3bdb', // flat_slab.dart
  '17a57a5f7194', // seismic_engine.dart
  '1828ff872985', // column_seismic_detail.dart
  '193238634ad3', // flat_slab.dart
  '198ed6a7853a', // strut_and_tie_engine.dart
  '1c8365bfb641', // wall_engine.dart
  '1d00e030666a', // beam_engine.dart
  '1d7d6a4753ee', // slab_thickness_path.dart
  '1db20fdd8993', // layout_engine.dart
  '1f3b77b4aa49', // pile_cap_engine.dart
  '8774fd3d13bb', // seismic_detailing.dart
  '52b16868e7af', // slab_top_mesh.dart
  '24668d539aa6', // beam_engine.dart
  '259023dcb0aa', // seismic_engine.dart
  '25b089831d5c', // beam_engine.dart
  '25bc919030df', // torsion_engine.dart
  '261eb97781ef', // stair_detailing.dart
  '264cd9fec1b3', // water_section_engine.dart
  '26e363e7edf7', // slab_engine.dart
  '2757a392c01a', // wind_special.dart
  '27b71ef1d2df', // wall_engine.dart
  '287985f4cb3d', // stair_detailing.dart
  '28e8d6a2932e', // flat_slab.dart
  '292c646aa4d8', // circular_column.dart
  '29c96e503e66', // walls_engine.dart
  '2a041b6beac3', // torsion_engine.dart
  '2af0bb957af0', // stair_detailing.dart
  '2d5f01db5c61', // torsion_engine.dart
  '2dd75433070f', // stair_engine.dart
  '301079086e38', // aggregate_engine.dart
  '3016049a0c51', // stair_detailing.dart
  '304896d6a7b2', // ribbed_slab.dart
  '30dfd7a717dd', // panelled_beams.dart
  '312a11c0b975', // strut_and_tie_engine.dart
  '322ca6191cfa', // column_seismic_detail.dart
  '325241c3183e', // column_seismic_detail.dart
  '33bcda76e7da', // panelled_beams.dart
  '34bf3dc3e6f7', // circular_column.dart
  '358ddf8bf254', // seismic_engine.dart
  '377e8faed1de', // stair_detailing.dart
  '3a152b9df621', // flat_slab.dart
  '3aa137323a91', // wall_engine.dart
  'f0243c19169c', // combination_engine.dart
  '3d96abeb4207', // slab_thickness_path.dart
  '3d9ba1064646', // wall_engine.dart
  '3ea6120def16', // panelled_beams.dart
  '3f1172f064b0', // walls_engine.dart
  '3faa0f76e0be', // slab_thickness_path.dart
  '42247a9ed83f', // seismic_engine.dart
  '4245376d4fe4', // flat_slab.dart
  '4269ad1822b2', // column_seismic_detail.dart
  '435a30457a39', // column_seismic_detail.dart
  '44bbada71862', // beam_engine.dart
  '43a8a699cac9', // wall_engine.dart
  '46cf513e9424', // column_seismic_detail.dart
  '47896d94c367', // slab_engine.dart
  '47a437bf6bc3', // beam_engine.dart
  '48d3c1c4c738', // wind_special.dart
  '49fe91949aef', // flat_slab.dart
  '4a47282d70c4', // column_seismic_detail.dart
  '4aebb70755f9', // schedule_engine.dart
  '4b58dda3f83b', // deep_beam_engine.dart
  '4c43c7bcb47d', // seismic_detailing.dart
  '4c639a937797', // corbel_engine.dart
  '4d451aa5a5e6', // beam_engine.dart
  '17e9bc451dba', // frame_joint_checks.dart
  '4ed20e918773', // column_seismic_detail.dart
  '501f528733c3', // pile_cap_engine.dart
  '50ccc8fd34ba', // wall_engine.dart
  '521decadb771', // wall_engine.dart
  '5286bd2f2285', // slab_engine.dart
  '54c42848b0e9', // portal_frame_engine.dart
  '561e0a96f63e', // stair_detailing.dart
  '5647d51efe20', // stair_detailing.dart
  '570d06adfcb1', // wall_engine.dart
  '580fb15fa11e', // beam_engine.dart
  '588793258a24', // beam_design.dart
  '595944acc488', // deep_beam_engine.dart
  '5bd6dfb52eb3', // joint_shear.dart
  '5be470007056', // beam_engine.dart
  '5c7869dfd8ad', // seismic_engine.dart
  '5dc381842b82', // walls_engine.dart
  '63a8125994d6', // seismic_engine.dart
  '64016283c48f', // wind_engine.dart
  '6463c7836a1a', // slab_engine.dart
  '657fae403f7f', // flat_slab.dart
  '66a26be27224', // tie_beam_engine.dart
  '66a75a63e3a7', // pile_cap_engine.dart
  '674ea185439f', // stair_detailing.dart
  '6761a233f857', // seismic_engine.dart
  '690f4cb57959', // stair_detailing.dart
  '6914e6ae0de2', // stair_detailing.dart
  '69f1a91b38d9', // wall_engine.dart
  '6b26c73e841c', // wall_engine.dart
  '6ccaaf020b35', // walls_engine.dart
  '6d508b2b4e6e', // stair_engine.dart
  '6de8433cd8bf', // walls_engine.dart
  '2a4ec50076f0', // stair_detailing.dart
  '6f57bcaaed8b', // strut_and_tie_engine.dart
  '6fc7b6fd1b56', // torsion_engine.dart
  '6ffed3bb83fb', // wind_engine.dart
  '71f10924cd53', // panelled_beams.dart
  '72ff486ad437', // walls_engine.dart
  'a60147756f17', // stair_detailing.dart
  '749465cf349a', // footing_engine.dart
  '7605e386e0dd', // column_seismic_detail.dart
  '7671d0e7f1d8', // ribbed_slab.dart
  '782d8395a1bc', // panelled_beams.dart
  '78e10061b8f1', // ribbed_slab.dart
  '78fc585e9112', // beam_engine.dart
  '79a83fad315d', // deep_beam_engine.dart
  '7a6286e1e77f', // stair_detailing.dart
  '7db4dd4ad120', // circular_column.dart
  '7f8ed32bdde7', // seismic_engine.dart
  '81357647ffb4', // layout_engine.dart
  '81b35d22e74e', // stair_engine.dart
  '823ebff5a883', // ribbed_slab.dart
  '829ec22bd2c9', // slab_engine.dart
  '82b5a25b8fc7', // walls_engine.dart
  '8572b7006632', // stair_detailing.dart
  '85894dd12aae', // stair_detailing.dart
  '882935471aa6', // walls_engine.dart
  '887d50f75fb4', // doubly_reinforced.dart
  '88c0f1a5347f', // column_seismic_detail.dart
  '89777f01d81c', // walls_engine.dart
  '8a33a4c09f57', // layout_engine.dart
  '8d56a64b175b', // seismic_engine.dart
  '8f83e3fd3a8a', // wall_engine.dart
  '8ffac2068343', // flat_slab.dart
  '9371b6c8d025', // stair_detailing.dart
  '9532ce5c8283', // wall_engine.dart
  '95a76664b235', // panelled_beams.dart
  '960a8455cdcc', // beam_engine.dart
  '98406ba7d7d7', // ribbed_slab.dart
  '9846186fa943', // wall_engine.dart
  '99de0f04a5d6', // layout_engine.dart
  '99fa9efb6294', // wall_engine.dart
  '9a21437797c3', // wall_engine.dart
  '9aeb50efe43c', // slab_thickness_path.dart
  '9e7104cf3fe9', // water_section_engine.dart
  '9ff442b44de2', // circular_column.dart
  'a0c7c7e8c0e5', // panelled_beams.dart
  'a132e27e2896', // flat_slab.dart
  'a13a5200b759', // walls_engine.dart
  'a1cea1814ad6', // slab_engine.dart
  'a42521eabd3a', // seismic_detailing.dart
  'a426f264fc11', // flat_slab.dart
  'a53a6147dfc7', // panelled_beams.dart
  'a54a4f1cd906', // column_seismic_detail.dart
  'a578276fa855', // walls_engine.dart
  'a5cf479aad4c', // beam_engine.dart
  'a6da31618b2f', // stair_detailing.dart
  'a70ea0f60c4f', // ribbed_slab.dart
  'a84bd1d187f7', // torsion_engine.dart
  'a8cf9445038a', // flat_slab.dart
  'a8f36b6e6109', // stair_detailing.dart
  'a96bf0b49282', // panelled_beams.dart
  'aa321e9fc0e9', // schedule_engine.dart
  'abf84b504d20', // stair_detailing.dart
  'acd8b23531d2', // walls_engine.dart
  'aced3cd2f2b8', // circular_column.dart
  'adbd4768a98b', // ribbed_slab.dart
  'add441892275', // slab_thickness_path.dart
  'b190e3c1d639', // flat_slab.dart
  'b428a2682b81', // beam_engine.dart
  'b456397bdded', // beam_engine.dart
  'b50d053ec8d7', // stair_detailing.dart
  'b523e85c2c43', // stair_detailing.dart
  'b68fbfe11139', // portal_frame_engine.dart
  'b6b9ed2f6d32', // column_seismic_detail.dart
  'b8481b5d8772', // footing_engine.dart
  'b85b5a049005', // panelled_beams.dart
  'b87b58e93115', // stair_shear.dart
  'b94e4d26fcd1', // doubly_reinforced.dart
  'ba98f6beffda', // walls_engine.dart
  'bb564a5a801a', // wind_special.dart
  'a74485cce81c', // combination_engine.dart
  'bc8417a1dd90', // stair_detailing.dart
  'bcb370622b9b', // column_interaction.dart
  'bcbadfd80f71', // slab_engine.dart
  'bd7661f96ab7', // beam_engine.dart
  'bfa36d6fd506', // beam_engine.dart
  'c02b36bb5a91', // stair_shear.dart
  'c02ef5fa7f13', // stair_detailing.dart
  'c4075a134aa0', // wall_engine.dart
  'c474825c6c5c', // walls_engine.dart
  'c7ad7ff8dfd3', // slab_thickness_path.dart
  'c81d8780fa0b', // seismic_engine.dart
  'c8a051551bc5', // wall_engine.dart
  'cb38cee16403', // walls_engine.dart
  'cb800dc503a4', // wall_engine.dart
  'cdaeb0dce359', // panelled_beams.dart
  'cecedaf60eaf', // beam_design.dart
  'd0136224720e', // panelled_beams.dart
  'd288ad1284e7', // strut_and_tie_engine.dart
  'd29e4b36cef5', // walls_engine.dart
  'd462f377e19f', // beam_design.dart
  'd4675184a06c', // schedule_engine.dart
  'd48490c4b2ef', // wind_engine.dart
  'd5a3188b306a', // pile_cap_engine.dart
  'd707eb83ca8b', // beam_engine.dart
  'd70fdbd74906', // wind_special.dart
  'd721615a4adf', // beam_engine.dart
  'd824a1d01f9d', // stair_detailing.dart
  'd82760870027', // seismic_engine.dart
  'da3dc29b2975', // seismic_engine.dart
  'da80b114faa7', // ribbed_slab.dart
  'db0c8b95b30b', // seismic_engine.dart
  'dc340c5773e7', // ribbed_slab.dart
  'dd2d322ff849', // column_seismic_detail.dart
  'dec7f3afdc33', // slab_two_way.dart
  'dee544687d27', // wall_engine.dart
  'e099ecf0f7bd', // footing_engine.dart
  'e1f737387aeb', // frame_joint_checks.dart
  'e2204f7122f2', // joint_shear.dart
  'e25337b58fa2', // wind_special.dart
  'e274f6977654', // stair_detailing.dart
  'e27bbc433559', // wind_special.dart
  'e444920c22a5', // stair_detailing.dart
  'e5268f4d6ee4', // stair_detailing.dart
  'e7f390630ff9', // column_seismic_detail.dart
  'e8e2b1721665', // seismic_engine.dart
  'ea7ec27ace71', // seismic_engine.dart
  'eaf37f0e7a51', // walls_engine.dart
  'eb026fce9a90', // walls_engine.dart
  'ee1d279dcacd', // column_seismic_detail.dart
  'eefc28e509ba', // doubly_reinforced.dart
  'ef1041837c2a', // stair_detailing.dart
  'ef15cde1850d', // beam_engine.dart
  'cad19cf5bade', // seismic_detailing.dart
  'f08c05da44e5', // stair_deflection.dart
  'f12ccad40c32', // panelled_beams.dart
  'f297427fde01', // flat_slab.dart
  'f2ce0ca49a06', // stair_shear.dart
  'f490547a17d1', // panelled_beams.dart
  'f4c471c46a77', // deep_beam_engine.dart
  'f4f60b0fa18f', // ribbed_slab.dart
  'f5cf25d59958', // layout_engine.dart
  'f84eb9eed6f8', // column_seismic_detail.dart
  'f9581b650d20', // walls_engine.dart
  'fa8454f645bd', // beam_engine.dart
  'fad039f9b065', // doubly_reinforced.dart
  'fbe31f18c672', // stair_engine.dart
  'fc53c8dba6cb', // beam_engine.dart
  'fc56483df99d', // wall_engine.dart
  'fcaafe6f55f4', // flat_slab.dart
  'fdc5b082b3a7', // wall_engine.dart
  'ff8f097322c4', // deep_beam_engine.dart
  '39a76464a577', // pile_cap_engine.dart, cl 6-7-1 item 2
  'f8a2c4eea8d1', // pile_cap_engine.dart, cl 6-7-1 item 5
  'fc9e36d0549c', // wall_clauses.dart
  '00c8a7e62b89', // wall_engine.dart
  'ce0944f6627f', // wall_engine.dart
  '8efb96f04173', // wall_engine.dart
  'c206de61ad93', // wall_engine.dart
  'cb79d4de84d2', // wall_engine.dart
  '4101d0b999c4', // wall_engine.dart
  '2a13bdbc08f1', // wall_engine.dart
  'f7c159a2b859', // wall_engine.dart
  '2b91ed4206e6', // wall_engine.dart
  '6f5170aa64a8', // wall_engine.dart
  'be930587bb3c', // wall_engine.dart
  'bba885a41230', // wall_engine.dart
  'f864e4d78933', // wall_engine.dart
  'fb811bf7071d', // wall_engine.dart
  '6f27ea62a39b', // wall_engine.dart
  'be2698b1e2cf', // wall_engine.dart
  'a4eb1337f217', // wall_engine.dart
  '09bc717605e4', // wall_engine.dart
  '5b60faab4d69', // wall_engine.dart
  'eb2a91861b70', // wall_engine.dart

  // The seismic engine and the frame geometry: every note that cites 8-x or
  // 6-8-2. Added by hand with the notes themselves, because the tool that
  // generates this list is not in this repository.
  'bdb976c010a3', // seismic_engine.dart
  '17a2fcd7bb40', // seismic_engine.dart
  '24b5d3e8cc59', // seismic_frame_geometry.dart
  '2ac8b8c2cbfa', // seismic_frame_geometry.dart
  'a5c8eab49fb0', // seismic_engine.dart
  '4eee651fb97b', // seismic_engine.dart
  '64a2928f516f', // seismic_engine.dart
  '82e4fe37c3e4', // seismic_frame_geometry.dart
  '8b590788f9b6', // seismic_frame_geometry.dart
  'a239fcb36d48', // seismic_engine.dart
  'b518b2b29641', // seismic_engine.dart
  'e0d40e4c1a49', // seismic_engine.dart
  'af5e8e98debf', // seismic_frame_geometry.dart
  'b94917526e6d', // seismic_engine.dart
  'd5ded4ae0a74', // seismic_frame_geometry.dart
  'efa3b5342888', // seismic_engine.dart
  'f1d89d07328d', // seismic_engine.dart

  // The footing equilibrium checks: 8-8-2-4 p.151. Both are also in the
  // tested set below: footing_equilibrium_test.dart asserts them with numbers.
  '29225ee32d8e', // footing_seismic.dart
  '0d7b37ee32e8', // footing_seismic.dart

  // The 0.90D fallback note: 8-8-2-4 p.151. Its Arabic is a dictionary key
  // now, so the sentence the scanner sees is the English half, which is the
  // one tracked here: the note is still a promise and still counted.
  'd22b10b22910', // seismic_engine.dart
  // The stair's 3-4-1 became 4-3-1-3-1 in the 2025 print: six notes were
  // renumbered, nothing else changed. Each replaces its own predecessor.
  '1c8735a19bad', // stair_detailing.dart
  '5c0222f1f6c6', // stair_detailing.dart
  '86ecc8862b97', // stair_detailing.dart
  '8cc988b9c09a', // stair_detailing.dart
  '9018b93ffab7', // stair_detailing.dart

  // The cover verdict's note was rewritten once more: the comparison is cover
  // against the greater of the durability table and Table 2-x, and the row says
  // which of the two governs. Same promise, new words.
  '7e957b453d01', // slab_engine.dart

  '723556e7163a', // clause_promise_inventory.dart

  // The deep beam's web steel, 4-2-2-7-1-ك: the grade row that says which of
  // the two ratios it took and on which grade list, the floor written on
  // A/(b s), and the 200 mm ceiling that sets a spacing the steel would allow
  // wider. All four are debt still: the numbers they print are asserted in
  // test/engine/deep_beam_engine_test.dart, the sentences are not.
  'd1bd93fad942',
  '5d11a381ccf1',
  'f84fc62cf3bf',
  '1d5f70185f1f',
  // The stair v76 delta rewrote these notes, so their keys are new: the old
  // keys it replaced are gone rather than left behind, because an inventory
  // entry that no note produces reads as a promise the code still makes.
  '16a7f80d8ac1', // stair_deflection.dart
  'd5f0a3015603', // stair_deflection.dart
  'ec7a3f2e8d4f', // stair_deflection.dart
  '552921c472e3', // stair_deflection.dart
  '6210d14991d9', // stair_detailing.dart
  'b3e677472453', // stair_detailing.dart
  '85eebdabfc31', // stair_detailing.dart
  '786099d2bfdd', // stair_detailing.dart
  '8dcfdf2e91c6', // stair_detailing.dart
  '95d73dc1b3a6', // stair_detailing.dart
  'f86319e82b3d', // stair_detailing.dart
  '8445fdb5b10f', // stair_detailing.dart
  '0e4be5a76912', // stair_takeoff.dart

  // The slab's clause rows of 6-2-1-2-3 (ECP 203-2025, printed 6-6/6-7). The
  // four row names say the clause they hold the panel to, and the item-2 note
  // says both the run the clause asks for and the lap 4-2-5-4-1 puts on it.
  // They are promises: the rows print beside a number, and the number is what
  // the clause decided.
  'f3e6f1671175', // slab_clause_checks.dart - top mesh, long, item 9
  'b0ff8d8d55c0', // slab_clause_checks.dart - top mesh, short, item 9
  '5756ec5df321', // slab_clause_checks.dart - bottom steel at supports, long, item 5
  '81628987bbb9', // slab_clause_checks.dart - bottom steel at supports, short, item 5
  '0089fce85cdf', // slab_clause_checks.dart - the item-2 note, English
  '748832781b58', // slab_clause_checks.dart - the item-2 note, Arabic
};

/// Promises that are registered debt: the note is cited, and a line here says
/// who is to verify it and why it is not verified yet.
///
/// The register has three states, not two, and a promise is always in exactly
/// one of them:
///
/// * **verified** - [kTestedClauseNoteHashes], and the test that asserts it is
///   named beside the hash.
/// * **registered debt** - here, with the owner and the reason it is still open.
/// * **unowned** - cited in the code and in none of the two above. The count is
///   held by `kUnownedCeiling` and may only fall: a new promise must arrive
///   either with a test or with an owner, never bare.
const Map<String, ({String who, String why})> kRegisteredDebt = {
  // The stair notes. Every one of them is a sentence the sheet prints beside a
  // deflection or a take-off number, and none is asserted by a test yet: the
  // stair's deflection test checks the arithmetic, not the wording that cites
  // the clause. The owner is the stair module; the reason is that the wording
  // has not been read against printed 4-62/4-63 and 4-57 to 4-59 yet.
    who: 'stair_deflection.dart',
    why: 'the sentence cites Eq [4-73]; the deflection test asserts the number, '
        'not the wording',
  ),
    who: 'stair_deflection.dart',
    why: 'Eq [4-77] is cited in a sentence no test reads',
  ),
    who: 'stair_deflection.dart',
    why: 'the L/360 limit of cl. 4-3-1-2 item (ب) is printed, and nobody has '
        'read the sentence against printed 4-63',
  ),
    who: 'stair_deflection.dart',
    why: 'the Arabic page prints the same limit; the Arabic wording is unread',
  ),
    who: 'stair_detailing.dart',
    why: 'Eq [4-73] cited in a detailing sentence, unread',
  ),
    who: 'stair_detailing.dart',
    why: 'the L/360 sentence of cl. 4-3-1-2 item (ب), unread',
  ),
    who: 'stair_detailing.dart',
    why: 'printed 4-63 and Eq [4-77] cited in one sentence, unread',
  ),
    who: 'stair_detailing.dart',
    why: 'the Arabic wording of the same sentence, unread',
  ),
    who: 'stair_detailing.dart',
    why: '4-3-1-3-1-2 and Eq [4-73] to [4-76] cited together with cl. 4-3-1-2, '
        'unread',
  ),
    who: 'stair_detailing.dart',
    why: 'L/360 for the live load with Eq [4-77], unread',
  ),
    who: 'stair_detailing.dart',
    why: 'the same L/360 limit of cl. 4-3-1-2 stated for the live load alone, '
        'unread',
  ),
    who: 'stair_detailing.dart',
    why: 'Eq [4-77] defined as delta_s = delta_D+L - delta_D, unread',
  ),
    who: 'stair_takeoff.dart',
    why: 'item 4-2-5-4 and table (4-9) are cited for the take-off number on '
        'printed 4-57 to 4-59, and no test reads the sentence that cites them',
  ),
};

/// Promises that are cited, untested, and owned by nobody.
///
/// The number is a ceiling, not a target: it may fall and it may not rise. A
/// promise added to the code has to arrive with a test or with an owner in
/// [kRegisteredDebt], so the bare count cannot grow while the debt is worked
/// down. 385 promises, 14 asserted, 13 registered with an owner: 358 bare.
const int kUnownedCeiling = 358;

/// Notes whose effect a test asserts today.
const Set<String> kTestedClauseNoteHashes = {
  // The footing's two equilibrium checks, 8-8-2-4 p.151: not notes but claims
  // with numbers behind them. footing_equilibrium_test.dart asserts both, with
  // the division printed - sliding 550 against 150, overturning against its
  // required factor - so they belong here and not in the note set.
  // The bar schedule's notes with a number in them, asserted by
  // test/engine/clause_bar_schedule_test.dart against the clause arithmetic
  // done by hand: the clear gap 7-3-3-1, the 40 phi floor 4-2-5-1, the bond
  // length 4-2-5-3-أ, the splice 1.3 L_d on 4-2-5-4-1 item c, and the 640 mm
  // floor that is 40 phi at the bar that carries it.
};
