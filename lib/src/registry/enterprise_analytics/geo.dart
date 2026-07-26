import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/enterprise_analytics/core.dart' as enterprise;

const Set<ChartType> tenunProEnterpriseGeoTypes = {ChartType.choropleth};

final tenunProChoroplethRegistration = ChartRegistration(
  type: ChartType.choropleth,
  typeString: 'choropleth',
  aliases: const ['map', 'geomap'],
  fromJson: enterprise.ChoroplethChartConfig.fromJson,
  description: 'Choropleth map chart',
  tags: const ['geo', 'enterprise', 'pro'],
);

final tenunProEnterpriseGeoChartRegistrations =
    List<ChartRegistration>.unmodifiable([tenunProChoroplethRegistration]);

final tenunProEnterpriseGeoChartsBundle = RegistrationBundle(
  name: 'tenun_pro_enterprise_geo',
  description: 'Commercial geospatial chart registrations.',
  registrations: tenunProEnterpriseGeoChartRegistrations,
);
