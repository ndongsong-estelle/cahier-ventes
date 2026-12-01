{{-- À faire relire : conformité à la loi camerounaise sur la protection des données personnelles. --}}
<!doctype html>
<html lang="fr">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Confidentialité · Sellam Now</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-white text-[#2E3354]">
<main class="max-w-2xl mx-auto p-5 text-lg leading-relaxed space-y-5">
    <h1 class="text-2xl font-bold text-[#0E1A4F]">Sellam Now : vos informations</h1>
    <p class="text-base text-[#646985]">Sellam Now est une application éditée par Ladons.</p>

    <section>
        <h2 class="font-bold text-[#0E1A4F]">Ce que nous gardons</h2>
        <ul class="list-disc pl-6">
            <li>Votre numéro de téléphone (et votre nom si vous l'indiquez), et ceux des personnes de votre équipe.</li>
            <li>Les informations de votre magasin : nom, téléphone, adresse, ville, logo.</li>
            <li>Vos articles (prix, stock, prix d'achat si vous le notez) et leurs photos.</li>
            <li>Vos ventes, paiements et remboursements, et les noms et numéros des clients que vous enregistrez.</li>
            <li>Le téléphone utilisé pour vous connecter (modèle, version d'Android et de l'app).</li>
        </ul>
    </section>

    <section>
        <h2 class="font-bold text-[#0E1A4F]">Pourquoi</h2>
        <p>Pour que l'app fonctionne : calculer vos totaux, vos dettes et votre stock, préparer vos reçus, partager le travail
            avec votre équipe et retrouver tout votre magasin si vous changez de téléphone.</p>
    </section>

    <section>
        <h2 class="font-bold text-[#0E1A4F]">Qui y a accès</h2>
        <p>Les personnes de votre magasin, selon le rôle que vous leur donnez. Chez Ladons, le tableau de suivi ne montre que des
            nombres (combien de ventes, d'articles, de clients), jamais vos montants, vos clients ni vos articles.
            Les photos et logos ne sont jamais publics. Rien n'est vendu ni donné à d'autres.</p>
    </section>

    <section>
        <h2 class="font-bold text-[#0E1A4F]">Vérification de votre numéro</h2>
        <p>Selon les réglages, votre numéro est vérifié par un message WhatsApp que vous envoyez vous-même, ou par un code reçu par SMS.
            Les codes sont gardés sous une forme illisible et ne servent qu'une fois.</p>
    </section>

    <section>
        <h2 class="font-bold text-[#0E1A4F]">Combien de temps</h2>
        <p>Tant que votre compte existe. Les ventes et paiements ne sont jamais modifiés : une annulation ou un remboursement
            s'ajoute à l'historique.</p>
    </section>

    <section>
        <h2 class="font-bold text-[#0E1A4F]">Supprimer votre compte</h2>
        <p>Dans l'app : Plus, puis « Supprimer mon compte ». Votre compte et vos connexions sont effacés. Si vous étiez seul dans
            votre magasin, le magasin et toutes ses informations sont effacés aussi ; sinon le magasin reste à votre équipe.
            Vous pouvez aussi nous écrire sur WhatsApp @if (config('pilote.support_whatsapp'))au {{ config('pilote.support_whatsapp') }}@endif.</p>
    </section>
</main>
</body>
</html>
