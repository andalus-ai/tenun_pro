import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart'
    as radial;
import '../../charts/enterprise_analytics/core.dart' as enterprise;

const Set<ChartType> tenunProEnterpriseCommonTypes = {
  ChartType.sparkline,
  ChartType.parallel,
  ChartType.wordcloud,
  ChartType.custom,
  ChartType.boxPlot,
  ChartType.violin,
};

final tenunProSparklineRegistration = ChartRegistration(
  type: ChartType.sparkline,
  typeString: 'sparkline',
  fromJson: enterprise.SparklineChartConfig.fromJson,
  description: 'Sparkline chart',
  tags: const ['common', 'trend', 'enterprise', 'pro'],
);

final tenunProParallelRegistration = ChartRegistration(
  type: ChartType.parallel,
  typeString: 'parallel',
  fromJson: enterprise.ParallelChartConfig.fromJson,
  description: 'Parallel coordinates chart',
  tags: const ['common', 'multivariate', 'enterprise', 'pro'],
);

final tenunProWordcloudRegistration = ChartRegistration(
  type: ChartType.wordcloud,
  typeString: 'wordcloud',
  fromJson: radial.WordcloudChartConfig.fromJson,
  description: 'Wordcloud chart',
  tags: const ['common', 'text', 'enterprise', 'pro'],
);

final tenunProCustomRegistration = ChartRegistration(
  type: ChartType.custom,
  typeString: 'custom',
  aliases: const ['plugin'],
  fromJson: enterprise.CustomChartConfig.fromJson,
  description: 'Custom chart extension type',
  tags: const ['common', 'custom', 'enterprise', 'pro'],
);

final tenunProBoxPlotRegistration = ChartRegistration(
  type: ChartType.boxPlot,
  typeString: 'boxplot',
  fromJson: enterprise.BoxPlotChartConfig.fromJson,
  description: 'Box plot chart',
  tags: const ['common', 'statistical', 'enterprise', 'pro'],
);

final tenunProViolinRegistration = ChartRegistration(
  type: ChartType.violin,
  typeString: 'violin',
  fromJson: enterprise.ViolinChartConfig.fromJson,
  description: 'Violin chart',
  tags: const ['common', 'statistical', 'enterprise', 'pro'],
);

final tenunProEnterpriseCommonChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      tenunProSparklineRegistration,
      tenunProParallelRegistration,
      tenunProWordcloudRegistration,
      tenunProCustomRegistration,
      tenunProBoxPlotRegistration,
      tenunProViolinRegistration,
    ]);

final tenunProEnterpriseCommonChartsBundle = RegistrationBundle(
  name: 'tenun_pro_enterprise_common',
  description:
      'Commercial common analytics registrations for operational dashboards.',
  registrations: tenunProEnterpriseCommonChartRegistrations,
);
