import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import 'enterprise_analytics/calendar.dart' as calendar;
import 'enterprise_analytics/common.dart' as common;
import 'enterprise_analytics/geo.dart' as geo;
import 'enterprise_analytics/matrix.dart' as matrix;

export 'enterprise_analytics/calendar.dart';
export 'enterprise_analytics/common.dart';
export 'enterprise_analytics/geo.dart';
export 'enterprise_analytics/matrix.dart';

const Set<ChartType> tenunProEnterpriseAnalyticsTypes = {
  ...matrix.tenunProEnterpriseMatrixTypes,
  ...calendar.tenunProEnterpriseCalendarTypes,
  ...geo.tenunProEnterpriseGeoTypes,
  ...common.tenunProEnterpriseCommonTypes,
};

final tenunProEnterpriseAnalyticsRegistrationBundles =
    List<RegistrationBundle>.unmodifiable([
      matrix.tenunProEnterpriseMatrixChartsBundle,
      calendar.tenunProEnterpriseCalendarChartsBundle,
      geo.tenunProEnterpriseGeoChartsBundle,
      common.tenunProEnterpriseCommonChartsBundle,
    ]);

final tenunProEnterpriseAnalyticsChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      ...matrix.tenunProEnterpriseMatrixChartRegistrations,
      ...calendar.tenunProEnterpriseCalendarChartRegistrations,
      ...geo.tenunProEnterpriseGeoChartRegistrations,
      ...common.tenunProEnterpriseCommonChartRegistrations,
    ]);
