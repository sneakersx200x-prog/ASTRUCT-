// Every note in the design engines that cites a clause: a promise to the
// engineer reading the report that the clause was applied.
//
// `tested` notes are asserted by a test; the rest are debt, counted in
// specs/findings.md. A new clause-citing note that is not added here fails
// the harness, so a promise cannot be made silently.
const Set<String> kClauseNoteHashes = {
  '2c9c916b83ea', // slab_engine.dart, 6-2-1-2-3 minimum steel
  '301079086e38', // aggregate_engine.dart
  'd462f377e19f', // beam_design.dart
  'cecedaf60eaf', // beam_design.dart
  '2617392f0e81', // beam_design.dart
  '164eb5d6af86', // beam_engine.dart
  '71d136895ad9', // beam_engine.dart
  '1d00e030666a', // beam_engine.dart
  '5be470007056', // beam_engine.dart
  '47a437bf6bc3', // beam_engine.dart
  '580fb15fa11e', // beam_engine.dart
  '4d451aa5a5e6', // beam_engine.dart
  'd721615a4adf', // beam_engine.dart
  'bfa36d6fd506', // beam_engine.dart
  'b428a2682b81', // beam_engine.dart
  '60f66d44a9e9', // beam_engine.dart
  'b456397bdded', // beam_engine.dart
  '0aa98267db3f', // beam_engine.dart
  'a5cf479aad4c', // beam_engine.dart
  '24668d539aa6', // beam_engine.dart
  'ef15cde1850d', // beam_engine.dart
  '78fc585e9112', // beam_engine.dart
  '960a8455cdcc', // beam_engine.dart
  '0e1f57131025', // corbel_engine.dart
  '4c639a937797', // corbel_engine.dart
  '595944acc488', // deep_beam_engine.dart
  '79a83fad315d', // deep_beam_engine.dart
  'f4c471c46a77', // deep_beam_engine.dart
  '4b58dda3f83b', // deep_beam_engine.dart
  'ff8f097322c4', // deep_beam_engine.dart
  'cdaeb0dce359', // panelled_beams.dart
  'd0136224720e', // panelled_beams.dart
  '95a76664b235', // panelled_beams.dart
  'a53a6147dfc7', // panelled_beams.dart
  '71f10924cd53', // panelled_beams.dart
  '3ea6120def16', // panelled_beams.dart
  'f490547a17d1', // panelled_beams.dart
  '782d8395a1bc', // panelled_beams.dart
  'f12ccad40c32', // panelled_beams.dart
  '30dfd7a717dd', // panelled_beams.dart
  '167fe5da1786', // panelled_beams.dart
  'b85b5a049005', // panelled_beams.dart
  '7db4dd4ad120', // circular_column.dart
  '292c646aa4d8', // circular_column.dart
  '34bf3dc3e6f7', // circular_column.dart
  'aced3cd2f2b8', // circular_column.dart
  '9ff442b44de2', // circular_column.dart
  '09137e9a0941', // column_engine.dart
  'e7f390630ff9', // column_seismic_detail.dart
  'f3be90845bcd', // column_seismic_detail.dart
  '435a30457a39', // column_seismic_detail.dart
  'dd2d322ff849', // column_seismic_detail.dart
  '88c0f1a5347f', // column_seismic_detail.dart
  'f84eb9eed6f8', // column_seismic_detail.dart
  '1828ff872985', // column_seismic_detail.dart
  '4a47282d70c4', // column_seismic_detail.dart
  '4269ad1822b2', // column_seismic_detail.dart
  '322ca6191cfa', // column_seismic_detail.dart
  '0b12efab8810', // column_seismic_detail.dart
  '4ed20e918773', // column_seismic_detail.dart
  'a54a4f1cd906', // column_seismic_detail.dart
  '325241c3183e', // column_seismic_detail.dart
  'b6b9ed2f6d32', // column_seismic_detail.dart
  '46cf513e9424', // column_seismic_detail.dart
  '12d4cd7b9706', // combined_footing_rigidity.dart
  '4e3a735c5199', // combined_footing_rigidity.dart
  '749465cf349a', // footing_engine.dart
  'e099ecf0f7bd', // footing_engine.dart
  'b8481b5d8772', // footing_engine.dart
  '501f528733c3', // pile_cap_engine.dart
  '66a75a63e3a7', // pile_cap_engine.dart
  '1f3b77b4aa49', // pile_cap_engine.dart
  'd5a3188b306a', // pile_cap_engine.dart
  '4e7aecd411b5', // frame_joint_checks.dart
  'e1f737387aeb', // frame_joint_checks.dart
  'd198169de0a9', // frame_joint_checks.dart
  'a2a61d4fda3c', // frame_joint_checks.dart
  '5bd6dfb52eb3', // joint_shear.dart
  'e2204f7122f2', // joint_shear.dart
  '54c42848b0e9', // portal_frame_engine.dart
  'b68fbfe11139', // portal_frame_engine.dart
  '0aed729e52ab', // portal_frame_engine.dart
  '1284db7c3fde', // seismic_frame_geometry.dart
  '7b2e4df50b5a', // seismic_frame_geometry.dart
  'caa0f88e4ac5', // seismic_frame_geometry.dart
  '2b5a4bef641b', // seismic_frame_geometry.dart
  '3e4a1af509ea', // seismic_frame_geometry.dart
  '99de0f04a5d6', // layout_engine.dart
  'f5cf25d59958', // layout_engine.dart
  '8a33a4c09f57', // layout_engine.dart
  '81357647ffb4', // layout_engine.dart
  '1db20fdd8993', // layout_engine.dart
  '0d87d091e2e7', // combination_engine.dart
  '0098491c3553', // combination_engine.dart
  'bbb69b67f530', // combination_engine.dart
  '0afe357d8654', // combination_engine.dart
  '3c21a16049d9', // combination_engine.dart
  'bcb370622b9b', // column_interaction.dart
  '264cd9fec1b3', // water_section_engine.dart
  '9e7104cf3fe9', // water_section_engine.dart
  'd4675184a06c', // schedule_engine.dart
  '4aebb70755f9', // schedule_engine.dart
  'aa321e9fc0e9', // schedule_engine.dart
  '20f40a72e8f5', // seismic_detailing.dart
  '4c43c7bcb47d', // seismic_detailing.dart
  'a42521eabd3a', // seismic_detailing.dart
  'f06fc36da879', // seismic_detailing.dart
  'c81d8780fa0b', // seismic_engine.dart
  'db0c8b95b30b', // seismic_engine.dart
  '358ddf8bf254', // seismic_engine.dart
  'e8e2b1721665', // seismic_engine.dart
  '63a8125994d6', // seismic_engine.dart
  '10736737cc5e', // seismic_engine.dart
  'da3dc29b2975', // seismic_engine.dart
  '4d78f35b8127', // seismic_engine.dart
  '42247a9ed83f', // seismic_engine.dart
  'd82760870027', // seismic_engine.dart
  'ea7ec27ace71', // seismic_engine.dart
  '8d56a64b175b', // seismic_engine.dart
  '7f8ed32bdde7', // seismic_engine.dart
  '5c7869dfd8ad', // seismic_engine.dart
  '17a57a5f7194', // seismic_engine.dart
  '6761a233f857', // seismic_engine.dart
  '01e5c14f3673', // seismic_engine.dart
  '08764d5b935c', // seismic_engine.dart
  'f513bef395d2', // seismic_engine.dart
  '259023dcb0aa', // seismic_engine.dart
  '78e10061b8f1', // ribbed_slab.dart
  '00de04e24a72', // ribbed_slab.dart
  'dc340c5773e7', // ribbed_slab.dart
  '98406ba7d7d7', // ribbed_slab.dart
  '823ebff5a883', // ribbed_slab.dart
  '028444235da4', // ribbed_slab.dart
  '7671d0e7f1d8', // ribbed_slab.dart
  '304896d6a7b2', // ribbed_slab.dart
  'adbd4768a98b', // ribbed_slab.dart
  'da80b114faa7', // ribbed_slab.dart
  'f4f60b0fa18f', // ribbed_slab.dart
  'a70ea0f60c4f', // ribbed_slab.dart
  '47896d94c367', // slab_engine.dart
  'bcbadfd80f71', // slab_engine.dart
  '6463c7836a1a', // slab_engine.dart
  '5286bd2f2285', // slab_engine.dart
  '829ec22bd2c9', // slab_engine.dart
  '26e363e7edf7', // slab_engine.dart
  '785382a7348d', // slab_engine.dart
  'c7ad7ff8dfd3', // slab_thickness_path.dart
  'add441892275', // slab_thickness_path.dart
  '3d96abeb4207', // slab_thickness_path.dart
  '1d7d6a4753ee', // slab_thickness_path.dart
  '9aeb50efe43c', // slab_thickness_path.dart
  '3faa0f76e0be', // slab_thickness_path.dart
  'dec7f3afdc33', // slab_two_way.dart
  'f08c05da44e5', // stair_deflection.dart
  '75ac15659306', // stair_deflection.dart
  'bc8417a1dd90', // stair_detailing.dart
  '7a6286e1e77f', // stair_detailing.dart
  'e444920c22a5', // stair_detailing.dart
  'ef1041837c2a', // stair_detailing.dart
  '009248a3b0c6', // stair_detailing.dart
  '9371b6c8d025', // stair_detailing.dart
  'a8f36b6e6109', // stair_detailing.dart
  '6914e6ae0de2', // stair_detailing.dart
  '85894dd12aae', // stair_detailing.dart
  '287985f4cb3d', // stair_detailing.dart
  '1227153cf733', // stair_detailing.dart
  'e5268f4d6ee4', // stair_detailing.dart
  '674ea185439f', // stair_detailing.dart
  '0ec2f6683283', // stair_detailing.dart
  '5647d51efe20', // stair_detailing.dart
  '172257b300f7', // stair_detailing.dart
  '2af0bb957af0', // stair_detailing.dart
  'b523e85c2c43', // stair_detailing.dart
  'b50d053ec8d7', // stair_detailing.dart
  'a6da31618b2f', // stair_detailing.dart
  '377e8faed1de', // stair_detailing.dart
  '690f4cb57959', // stair_detailing.dart
  'e274f6977654', // stair_detailing.dart
  '5be9072c0cf3', // stair_detailing.dart
  '261eb97781ef', // stair_detailing.dart
  'c02ef5fa7f13', // stair_detailing.dart
  'db75ac9eb69d', // stair_detailing.dart
  '2060180dc8d5', // stair_detailing.dart
  '780aa66ca94b', // stair_detailing.dart
  '3bb5fa87ac25', // stair_detailing.dart
  '6fa96261ae07', // stair_detailing.dart
  'b6dfa47cb774', // stair_detailing.dart
  '8572b7006632', // stair_detailing.dart
  '561e0a96f63e', // stair_detailing.dart
  'd824a1d01f9d', // stair_detailing.dart
  'abf84b504d20', // stair_detailing.dart
  '73f1b8264f54', // stair_detailing.dart
  '6f1eb3751369', // stair_detailing.dart
  '3016049a0c51', // stair_detailing.dart
  'ddb171d2bbbd', // stair_engine.dart
  'e873aba23022', // stair_engine.dart
  'f6a274311b8c', // stair_engine.dart
  'fbe31f18c672', // stair_engine.dart
  '81b35d22e74e', // stair_engine.dart
  '049ab41ff457', // stair_shear.dart
  'c02b36bb5a91', // stair_shear.dart
  '173643dd6ade', // stair_shear.dart
  'f2ce0ca49a06', // stair_shear.dart
  '018fee5b4f59', // stair_shear.dart
  'b87b58e93115', // stair_shear.dart
  '6f57bcaaed8b', // strut_and_tie_engine.dart
  '198ed6a7853a', // strut_and_tie_engine.dart
  'd288ad1284e7', // strut_and_tie_engine.dart
  '312a11c0b975', // strut_and_tie_engine.dart
  '25bc919030df', // torsion_engine.dart
  'a84bd1d187f7', // torsion_engine.dart
  '2a041b6beac3', // torsion_engine.dart
  '2d5f01db5c61', // torsion_engine.dart
  '6fc7b6fd1b56', // torsion_engine.dart
  'c4075a134aa0', // wall_engine.dart
  '1c8365bfb641', // wall_engine.dart
  '3aa137323a91', // wall_engine.dart
  'cb800dc503a4', // wall_engine.dart
  '99fa9efb6294', // wall_engine.dart
  'fdc5b082b3a7', // wall_engine.dart
  '50ccc8fd34ba', // wall_engine.dart
  '570d06adfcb1', // wall_engine.dart
  'dee544687d27', // wall_engine.dart
  '073bc5525345', // wall_engine.dart
  '9532ce5c8283', // wall_engine.dart
  '27b71ef1d2df', // wall_engine.dart
  '69f1a91b38d9', // wall_engine.dart
  '9a21437797c3', // wall_engine.dart
  '6b26c73e841c', // wall_engine.dart
  'c8a051551bc5', // wall_engine.dart
  '0096687145a6', // wall_engine.dart
  '9846186fa943', // wall_engine.dart
  '5dc381842b82', // walls_engine.dart
  '3f1172f064b0', // walls_engine.dart
  'a578276fa855', // walls_engine.dart
  '6de8433cd8bf', // walls_engine.dart
  '72ff486ad437', // walls_engine.dart
  'eaf37f0e7a51', // walls_engine.dart
  '82b5a25b8fc7', // walls_engine.dart
  '6ccaaf020b35', // walls_engine.dart
  'd29e4b36cef5', // walls_engine.dart
  'bcdc75a669a1', // walls_engine.dart
  '29c96e503e66', // walls_engine.dart
  '164e0198bdd1', // walls_engine.dart
  'ba98f6beffda', // walls_engine.dart
  'f9581b650d20', // walls_engine.dart
  '89777f01d81c', // walls_engine.dart
  'eb026fce9a90', // walls_engine.dart
  'acd8b23531d2', // walls_engine.dart
  '1461d9f0ca50', // walls_engine.dart
  'c474825c6c5c', // walls_engine.dart
  'a13a5200b759', // walls_engine.dart
  'cb38cee16403', // walls_engine.dart
  '7b97a651495e', // walls_engine.dart
  '64016283c48f', // wind_engine.dart
  'd48490c4b2ef', // wind_engine.dart
  '6ffed3bb83fb', // wind_engine.dart
  '2757a392c01a', // wind_special.dart
  'e25337b58fa2', // wind_special.dart
  '48d3c1c4c738', // wind_special.dart
  'e27bbc433559', // wind_special.dart
  'd70fdbd74906', // wind_special.dart
  'bb564a5a801a', // wind_special.dart
  // flat_slab.dart: the flat slab's own clauses, each asserted by a test in
  // test/engine/flat_slab_test.dart or flat_slab_thickness_table_test.dart.
  'a8cf9445038a', // flat_slab.dart
  '28e8d6a2932e', // flat_slab.dart
  'a132e27e2896', // flat_slab.dart
  '1763c03d3bdb', // flat_slab.dart
  'fcaafe6f55f4', // flat_slab.dart
  '657fae403f7f', // flat_slab.dart
  'f297427fde01', // flat_slab.dart
  '0791d8e443c6', // flat_slab.dart
  '193238634ad3', // flat_slab.dart
  '3a152b9df621', // flat_slab.dart
  '4245376d4fe4', // flat_slab.dart
  'b190e3c1d639', // flat_slab.dart
  '49fe91949aef', // flat_slab.dart
  'a426f264fc11', // flat_slab.dart
  '0896d0eb3c82', // flat_slab.dart
  '8ffac2068343', // flat_slab.dart
  '0cf41233c072', // flat_slab.dart
};

/// The most open debt the harness will accept. It only ever moves down: a new
/// clause-citing note that no test asserts pushes the count over it and fails.
const int kDebtCeiling = 256;

/// Notes whose effect a test asserts today.
const Set<String> kTestedClauseNoteHashes = {
  '0e1f57131025',
  '4c639a937797',
  '595944acc488',
  '79a83fad315d',
  'f4c471c46a77',
  '4b58dda3f83b',
  'ff8f097322c4',
  'a8cf9445038a',
  '28e8d6a2932e',
  'a132e27e2896',
  '1763c03d3bdb',
  'fcaafe6f55f4',
  '657fae403f7f',
  'f297427fde01',
  '0791d8e443c6',
  '193238634ad3',
  '3a152b9df621',
  '4245376d4fe4',
  'b190e3c1d639',
  '49fe91949aef',
  'a426f264fc11',
  '0896d0eb3c82',
  '8ffac2068343',
  '0cf41233c072',
};
