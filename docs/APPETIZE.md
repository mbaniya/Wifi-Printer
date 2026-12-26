# Browser review with Appetize

Only the feature/mobile-visual-review branch publishes previews. Each successful native job can publish its own tested debug APK or zipped simulator app. No release signing or production distribution is involved. The two jobs can finish independently, so check the commit in the Appetize build notes before comparing versions.

## Connect

1. Sign in to [Appetize](https://appetize.io/apps). Under Organization → API Tokens generate a dedicated token for WiFi Printer with the minimum upload permissions. Check plan availability before enabling automation.
2. Save it directly in [GitHub Actions secrets](https://github.com/mbaniya/Wifi-Printer/settings/secrets/actions/new) as `APPETIZE_API_TOKEN`. Do not paste it into chat, a commit or an issue.
3. Push a development update or run Mobile visual review on this branch. Adding a secret alone does not trigger a new run. With no token, the upload jobs skip transfer and record that fact in the job summary.
4. After upload, open [Android](https://appetize.io/apps/android/org.wifiprinter.mobile) or [iPhone](https://appetize.io/apps/ios/com.mbaniya.PrintConf) while signed in. Choose a compatible device and OS. Check the build permission is authenticated in the Appetize dashboard. Use synthetic files only. Cloud devices cannot reach the owner's home printer by default.

The upload jobs request authenticated access and do not publish build-specific keys. If the account does not permit this configuration, check the dashboard before retrying. Do not switch to public sharing automatically.

## Disconnect and clean up

Stop new uploads by removing the GitHub secret and revoking the dedicated token in Appetize. Review any running jobs. In [Apps](https://appetize.io/apps), select each platform and delete its individual WiFi Printer review builds. Check both build lists, including older versions. Deleting a GitHub artifact or revoking a token does not delete an Appetize copy. For account records, backups or retention questions, contact Appetize support.
