import { Guard } from "../../../../components/shell";
import { CampaignForm } from "../../../../features/notifications/campaign-form";
export default function Page() {
  return (
    <Guard permission="notifications.create">
      <div className="stack">
        <div>
          <h1>Send notification</h1>
          <p className="muted">
            Enter the message, then send it now or schedule it for later.
          </p>
        </div>
        <CampaignForm />
      </div>
    </Guard>
  );
}
