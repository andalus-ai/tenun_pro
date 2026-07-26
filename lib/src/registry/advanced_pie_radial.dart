import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../charts/advanced_pie_radial/pie.dart' as pie;
import '../charts/advanced_pie_radial/radial.dart' as radial;

const Set<ChartType> tenunProAdvancedPieRadialTypes = {
  ChartType.halfDonut,
  ChartType.paddedPie,
  ChartType.nightingale,
  ChartType.nestedPie,
  ChartType.partitionPie,
  ChartType.customizedPie,
  ChartType.pieLabelAlign,
  ChartType.pieSpecialLabel,
  ChartType.gauge,
  ChartType.radar,
  ChartType.polarBar,
  ChartType.tangentialPolarBar,
  ChartType.polarLine,
  ChartType.radial,
  ChartType.bullet,
};

final tenunProHalfDonutRegistration = ChartRegistration(
  type: ChartType.halfDonut,
  typeString: 'halfdonut',
  aliases: const ['semicircle'],
  fromJson: pie.HalfDonutChartConfig.fromJson,
  description: 'Half donut chart',
  tags: const ['pie', 'pro'],
);

final tenunProPaddedPieRegistration = ChartRegistration(
  type: ChartType.paddedPie,
  typeString: 'paddedpie',
  aliases: const ['gappedpie'],
  fromJson: pie.PaddedPieChartConfig.fromJson,
  description: 'Padded pie chart',
  tags: const ['pie', 'pro'],
);

final tenunProNightingaleRegistration = ChartRegistration(
  type: ChartType.nightingale,
  typeString: 'nightingale',
  aliases: const ['rose'],
  fromJson: pie.NightingaleChartConfig.fromJson,
  description: 'Nightingale rose chart',
  tags: const ['pie', 'polar', 'pro'],
);

final tenunProNestedPieRegistration = ChartRegistration(
  type: ChartType.nestedPie,
  typeString: 'nestedpie',
  aliases: const ['concentric'],
  fromJson: pie.NestedPieChartConfig.fromJson,
  description: 'Nested concentric pie chart',
  tags: const ['pie', 'pro'],
);

final tenunProPartitionPieRegistration = ChartRegistration(
  type: ChartType.partitionPie,
  typeString: 'partitionpie',
  aliases: const ['drilldownpie'],
  fromJson: pie.PartitionPieChartConfig.fromJson,
  description: 'Partition pie chart',
  tags: const ['pie', 'pro'],
);

final tenunProCustomizedPieRegistration = ChartRegistration(
  type: ChartType.customizedPie,
  typeString: 'customizedpie',
  aliases: const ['custompie'],
  fromJson: pie.CustomizedPieConfig.fromJson,
  description: 'Customized pie chart',
  tags: const ['pie', 'pro'],
);

final tenunProPieLabelAlignRegistration = ChartRegistration(
  type: ChartType.pieLabelAlign,
  typeString: 'pielabelalign',
  aliases: const ['alignedlabels'],
  fromJson: pie.PieLabelAlignConfig.fromJson,
  description: 'Pie label align chart',
  tags: const ['pie', 'pro'],
);

final tenunProPieSpecialLabelRegistration = ChartRegistration(
  type: ChartType.pieSpecialLabel,
  typeString: 'piespeciallabel',
  aliases: const ['richlabelpie'],
  fromJson: pie.PieSpecialLabelConfig.fromJson,
  description: 'Pie special rich-label chart',
  tags: const ['pie', 'pro'],
);

final tenunProGaugeRegistration = ChartRegistration(
  type: ChartType.gauge,
  typeString: 'gauge',
  fromJson: radial.GaugeChartConfig.fromJson,
  description: 'Gauge chart',
  tags: const ['radial', 'gauge', 'pro'],
);

final tenunProRadarRegistration = ChartRegistration(
  type: ChartType.radar,
  typeString: 'radar',
  aliases: const ['spider', 'web'],
  fromJson: radial.RadarChartConfig.fromJson,
  description: 'Radar chart',
  tags: const ['radial', 'pro'],
);

final tenunProPolarBarRegistration = ChartRegistration(
  type: ChartType.polarBar,
  typeString: 'polarbar',
  aliases: const ['polar_bar'],
  fromJson: radial.PolarBarChartConfig.fromJson,
  description: 'Polar bar chart',
  tags: const ['radial', 'pro'],
);

final tenunProTangentialPolarBarRegistration = ChartRegistration(
  type: ChartType.tangentialPolarBar,
  typeString: 'tangentialpolarbar',
  aliases: const ['polarbartangential'],
  fromJson: radial.TangentialPolarBarConfig.fromJson,
  description: 'Tangential polar bar chart',
  tags: const ['radial', 'polar', 'pro'],
);

final tenunProPolarLineRegistration = ChartRegistration(
  type: ChartType.polarLine,
  typeString: 'polarline',
  aliases: const ['spiderline'],
  fromJson: radial.PolarLineChartConfig.fromJson,
  description: 'Polar line chart',
  tags: const ['radial', 'polar', 'pro'],
);

final tenunProRadialRegistration = ChartRegistration(
  type: ChartType.radial,
  typeString: 'radial',
  fromJson: radial.RadialChartConfig.fromJson,
  description: 'Radial chart',
  tags: const ['radial', 'pro'],
);

final tenunProBulletRegistration = ChartRegistration(
  type: ChartType.bullet,
  typeString: 'bullet',
  fromJson: radial.BulletChartConfig.fromJson,
  description: 'Bullet KPI chart',
  tags: const ['radial', 'kpi', 'pro'],
);

final tenunProAdvancedPieRadialChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      tenunProHalfDonutRegistration,
      tenunProPaddedPieRegistration,
      tenunProNightingaleRegistration,
      tenunProNestedPieRegistration,
      tenunProPartitionPieRegistration,
      tenunProCustomizedPieRegistration,
      tenunProPieLabelAlignRegistration,
      tenunProPieSpecialLabelRegistration,
      tenunProGaugeRegistration,
      tenunProRadarRegistration,
      tenunProPolarBarRegistration,
      tenunProTangentialPolarBarRegistration,
      tenunProPolarLineRegistration,
      tenunProRadialRegistration,
      tenunProBulletRegistration,
    ]);
