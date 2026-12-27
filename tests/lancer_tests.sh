#!/bin/sh
# Lance tous les tests du projet. Usage : GODOT=/chemin/vers/godot tests/lancer_tests.sh
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.." || exit 1
$GODOT --headless --path . --import >/dev/null 2>&1
ok=0
for t in test_donnees test_biomes_larges test_plans test_a_plat test_sommeil test_dormir test_assets test_seeds test_eau test_boucle test_tribu test_suite_tribu test_climat test_saisons test_meteo test_oiseaux test_predateurs test_grottes test_vent test_astuces test_minage test_batiments test_recettes test_terrier test_inventaire test_voisins test_zoom test_artisanat test_outils test_carte test_faune_carte test_vegetation_biome test_rencontres_carte test_camp test_epoques test_patauger test_savoirs_carte test_mises_a_jour test_sol_carte test_envol test_cueillette test_predateurs_carte test_tanieres test_vues test_bronze test_antiquite test_effets test_hiver_cuisine test_sons test_debut_rapide test_traces_carte test_assises_carte test_fenetre_poste test_outils_en_main test_feu test_conditions_reelles test_pistes test_ramassage_continu test_guide test_ages_sauvegarde test_atlas test_monde_vivant test_deroule_butin test_pile test_feuilles_sol test_fluidite_tribu test_creation test_grotte_depart test_cinematique test_ensemble test_interieur_grottes test_entree_grotte test_fuite_eau test_chasse test_reserve test_tactile test_critique test_longue_partie test_debutant test_passage_bronze test_poissons_eau test_placement test_arbre_vue test_foyer_eteint test_manque test_sens_betes test_chantiers test_resine test_barre test_glisser test_repertoire test_souffle test_point_eau test_inconnu_approche test_age_bronze test_cite test_perils test_commerce test_regne test_tri_ramassage test_epingles test_long_pas test_combat test_defile test_sol_atelier test_fleches test_deconstruire test_renfort test_tenue test_degager test_camera test_au_lieu test_interieurs test_feu_abri test_appui_porte test_repousse test_creatif test_ensemble_creatif test_troupeau test_hors_de_l_eau test_palissade test_canaux test_elevage test_tenues_epoque test_vetements test_diplomatie test_bataille test_campagne test_bataille_reelle test_theatre test_espions test_pont test_paysages test_conservation test_caravanes test_enclos_etanche test_champs test_echelle test_marine test_sons_dangers test_rivieres test_port_rives test_confort test_telephone test_moyen_age test_sons_monde test_industriel; do
	echo "== $t"
	# cadence fixe (et plus rapide que le temps réel) : ces tests mesurent des poursuites, des allées et venues ou des chemins en un nombre d'images
	pas=""
	case "$t" in test_fuite_eau|test_point_eau|test_combat|test_troupeau|test_elevage|test_enclos_etanche|test_palissade|test_canaux|test_fleches|test_sons_dangers|test_rencontres_carte) pas="--fixed-fps 60" ;; esac
	sortie=$(timeout 1200 $GODOT --headless $pas --path . -s tests/$t.gd </dev/null 2>&1) || ok=1
	echo "$sortie" | grep -E "ok |ÉCHEC|RÉUSSI|ÉCHOUÉ|graines|vérifiés|Données|SCRIPT ERROR" || true
done
exit $ok
