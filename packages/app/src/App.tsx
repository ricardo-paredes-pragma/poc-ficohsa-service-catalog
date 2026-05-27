import { createApp } from '@backstage/frontend-defaults';
import apiDocsPlugin from '@backstage/plugin-api-docs/alpha';
import catalogPlugin from '@backstage/plugin-catalog/alpha';
import notificationsPlugin from '@backstage/plugin-notifications/alpha';
import signalsPlugin from '@backstage/plugin-signals/alpha';
import techDocsPlugin from '@backstage/plugin-techdocs/alpha';
import techInsightsPlugin from '@backstage-community/plugin-tech-insights/alpha';
import { navModule } from './modules/nav';

export default createApp({
  features: [
    catalogPlugin,
    apiDocsPlugin,
    techDocsPlugin,
    techInsightsPlugin,
    notificationsPlugin,
    signalsPlugin,
    navModule,
  ],
});
