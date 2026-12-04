enum CrossPathLegalText {
    static var privacy: String {
        basePrivacy + (NetworkingBuildConfiguration.experimentalDiscoveryEnabled ? betaPrivacy : (NetworkingBuildConfiguration.cloudNetworkingEnabled ? productionPrivacy : ""))
    }
    private static let basePrivacy = """
    CrossPath Privacy Policy

    CrossPath is designed for nearby networking with local-first discovery and optional online safety reporting. Profile details, preferences, encounters, favourites, connections, messages and identity information may be stored on your device.

    Bluetooth and sharing
    When discovery is enabled, participating nearby devices can exchange profile information and device identity information. Review Privacy & Security to control profile sharing. Accepted connections may exchange messages and voluntarily share contact details. Recipients may retain or copy information you share. Encryption does not guarantee that another person's identity is genuine.

    Camera and notifications
    Camera access is used to scan networking QR cards. Optional local notifications alert you to networking activity. QR cards can be copied or forwarded by recipients.

    Support and reports
    When you submit an online safety report, CrossPath creates or reuses a pseudonymous reporting account through Supabase. The service receives an account identifier, reported profile identifier, report reference, reason, description, discovery source and submission time. Authentication credentials and retry references are stored in the device Keychain. The service and its infrastructure may process network and request metadata. Reports are used to investigate abuse, prevent misuse and respond to safety concerns. Reports may be retained for safety or legal purposes; contact support to request access or deletion. Do not include unnecessary personal information.

    If you send an email to support, we receive your email address and the information you choose to include. We use it to respond, investigate safety concerns and manage requests. Email is handled by our email provider. Do not send unnecessary sensitive information.

    Your choices
    Use Privacy & Security to manage sharing, block profiles, export or delete local data. Local deletion does not erase copies on other devices, backups, previously sent emails or online safety reports. Reporting credentials and retry references are retained separately to preserve report continuity and rate limits. Use Personal data to delete the online reporting account and its local credentials. Safety reports may remain for safety or legal purposes. Contact support to request access to or deletion of retained reporting data. Contact support for requests concerning information held by support.

    Contact
    kanova.support@gmail.com
    """
    private static let betaPrivacy = """


    Development and Beta networking
    Optional cloud accounts use email authentication through the development Supabase project. Uploaded profile details, account and device identifiers, presence, connections, cloud messages and reports may be stored on that service. Cloud messages are not represented as end-to-end encrypted. Reported messages and reasons may be retained for moderation.

    Optional geographic discovery sends coordinates rounded to two decimal places to the server, associated with your account. Nearby results expose profile information rather than coordinates. Presence is designed to expire after 90 seconds; expiry does not necessarily delete logs or backups. Turn off location sharing to stop publishing. Wi-Fi discovery uses the local network to exchange information with participating peers. Nearby Interaction measures proximity to consenting supported peers; NFC reads networking cards.

    Use test information only. Cloud account deletion is available through Cloud Tools; local deletion does not necessarily remove cloud records or copies held by others. Contact support for retention and deletion questions.
    """
    private static let productionPrivacy = """


    Optional online networking
    Cloud accounts use email authentication through Supabase. If you enable profile synchronization, your name, profession, biography and interests are uploaded. Account and device identifiers, presence, connections, cloud messages and reports may be stored online. Cloud messages are not end-to-end encrypted. Reported messages and reasons may be retained for moderation.

    Optional geographic discovery sends coordinates rounded to two decimal places to the server, associated with your account. Nearby results expose profile information rather than coordinates. Presence is designed to expire after 90 seconds; logs and backups may persist. Turn off location discovery to stop publishing. Wi-Fi discovery exchanges information with participating peers on the local network.

    Delete your cloud account through Cloud Account. Local deletion does not remove cloud records or copies held by others. Contact support for retention and deletion questions.
    """
    static let terms = """
    CrossPath Terms of Use

    Use CrossPath lawfully and respectfully. Provide accurate information and share only information you have permission to share. Do not harass, impersonate, scam or exploit others.

    Nearby discovery depends on compatible devices, Bluetooth availability and range. CrossPath does not guarantee identity, compatibility, opportunities or delivery of messages. Exercise care when meeting others or sharing contact details.

    Objectionable content and abusive behavior are not permitted. CrossPath uses a limited local content filter; it cannot detect every violation. You can report and block users. Blocking is local to your device; CrossPath does not currently provide centralized account suspension or remote deletion of content.

    Nothing in these terms limits rights that cannot lawfully be waived. Apple's applicable licensed application terms also apply.

    Contact: kanova.support@gmail.com
    """
    static let guidelines = """
    CrossPath Community Guidelines

    Treat others with respect, respect personal boundaries, provide honest profile information and obtain consent before sharing another person's information.

    Harassment, bullying, threats, hate speech, discrimination, sexually explicit or abusive content, impersonation, fraud, scams, spam, exploitation and unlawful activity are prohibited.

    Use Report User to report concerns and Block to prevent further interactions with a known identity on your device. Reports are reviewed by support within the capabilities of the service. For immediate danger, contact local emergency services.

    Contact: kanova.support@gmail.com
    """
}
