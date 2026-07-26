import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart'
    as radial_network;

const Set<ChartType> tenunProGraphTypes = {ChartType.network};

final tenunProNetworkRegistration = ChartRegistration(
  type: ChartType.network,
  typeString: 'network',
  fromJson: radial_network.NetworkChartConfig.fromJson,
  description: 'Network chart',
  tags: const ['graph', 'relational', 'pro'],
);

final tenunProGraphChartRegistrations = List<ChartRegistration>.unmodifiable([
  tenunProNetworkRegistration,
]);

final tenunProGraphChartsBundle = RegistrationBundle(
  name: 'tenun_pro_graph',
  description: 'Commercial network graph registrations.',
  registrations: tenunProGraphChartRegistrations,
);
