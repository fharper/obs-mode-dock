// The Switcheroo: an OBS dock with one button per recording mode.
// Each button switches to the profile and the scene that share its name,
// and the button of the mode that is on stays highlighted.
// Buttons are clicked on the UI thread, which is where OBS expects
// profile switches to happen.

#include <obs-module.h>
#include <obs-frontend-api.h>

#include <QtWidgets/QPushButton>
#include <QtWidgets/QVBoxLayout>
#include <QtWidgets/QWidget>
#include <QtCore/QPointer>
#include <QtCore/QSignalBlocker>

#include <cstring>
#include <iterator>

// The semicolon lets cppcheck parse the rest of the file.
OBS_DECLARE_MODULE();

static const char *MODES[] = {"Tutorials", "Shorts"};

// OBS deletes the dock when it closes, so QPointer turns null instead of dangling.
static QPointer<QPushButton> buttons[std::size(MODES)];

static bool is_current_profile(const char *name)
{
	char *current = obs_frontend_get_current_profile();
	bool same = current && strcmp(current, name) == 0;
	bfree(current);
	return same;
}

static bool is_current_scene(const char *name)
{
	obs_source_t *current = obs_frontend_get_current_scene();
	bool same = current && strcmp(obs_source_get_name(current), name) == 0;
	obs_source_release(current);
	return same;
}

// A mode is on when both its profile and its scene are the current ones.
static void update_buttons()
{
	for (size_t i = 0; i < std::size(MODES); i++) {
		if (!buttons[i])
			continue;
		// Setting the state here must not count as a press.
		QSignalBlocker blocker(buttons[i]);
		buttons[i]->setChecked(is_current_profile(MODES[i]) && is_current_scene(MODES[i]));
	}
}

// Keeps the highlight right when the profile or scene is changed from elsewhere in OBS.
static void on_frontend_event(enum obs_frontend_event event, void *)
{
	switch (event) {
	case OBS_FRONTEND_EVENT_FINISHED_LOADING:
	case OBS_FRONTEND_EVENT_PROFILE_CHANGED:
	case OBS_FRONTEND_EVENT_SCENE_CHANGED:
	case OBS_FRONTEND_EVENT_SCENE_COLLECTION_CHANGED:
		update_buttons();
		break;
	default:
		break;
	}
}

static bool switch_profile(const char *name)
{
	if (!is_current_profile(name))
		obs_frontend_set_current_profile(name);

	// OBS silently ignores an unknown profile name, so check that it took.
	if (!is_current_profile(name)) {
		blog(LOG_WARNING, "[the-switcheroo] Could not switch to profile '%s'", name);
		return false;
	}
	return true;
}

static bool switch_scene(const char *name)
{
	obs_source_t *scene = obs_get_source_by_name(name);
	if (!scene) {
		blog(LOG_WARNING, "[the-switcheroo] No scene named '%s'", name);
		return false;
	}
	obs_frontend_set_current_scene(scene);
	obs_source_release(scene);
	return true;
}

static void switch_mode(const char *name)
{
	bool profile = switch_profile(name);
	bool scene = switch_scene(name);
	if (profile && scene)
		blog(LOG_INFO, "[the-switcheroo] Switched to '%s'", name);
}

bool obs_module_load(void)
{
	auto *dock = new QWidget();
	auto *layout = new QVBoxLayout(dock);

	for (size_t i = 0; i < std::size(MODES); i++) {
		const char *mode = MODES[i];
		auto *button = new QPushButton(mode, dock);
		button->setCheckable(true);
		// Toggled covers mouse clicks and Accessibility presses alike. A press flips
		// the button itself, so set it from the real state afterwards.
		QObject::connect(button, &QPushButton::toggled, [mode](bool) {
			switch_mode(mode);
			update_buttons();
		});
		layout->addWidget(button);
		buttons[i] = button;
	}
	layout->addStretch();

	// OBS takes ownership of the widget only when the dock is added.
	if (!obs_frontend_add_dock_by_id("the-switcheroo", "The Switcheroo", dock)) {
		delete dock;
		return false;
	}

	obs_frontend_add_event_callback(on_frontend_event, nullptr);
	return true;
}

void obs_module_unload(void)
{
	obs_frontend_remove_event_callback(on_frontend_event, nullptr);
}

const char *obs_module_name(void)
{
	return "The Switcheroo";
}
