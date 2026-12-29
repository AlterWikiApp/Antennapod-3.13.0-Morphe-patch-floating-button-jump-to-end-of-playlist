package app.queuefab.extension;

import android.content.res.Resources;
import android.view.View;

import androidx.recyclerview.widget.RecyclerView;

public final class QueueScrollToEndExtension {

    private static final String FAB_ID_NAME = "queue_scroll_to_end_fab";
    private static final String RECYCLER_VIEW_ID_NAME = "recyclerView";
    private static final String SELECT_MENU_ID_NAME = "floatingSelectMenu";

    private QueueScrollToEndExtension() {
    }

    public static void attachToQueueView(View root) {
        if (root == null) {
            return;
        }
        Resources resources = root.getResources();
        String packageName = root.getContext().getPackageName();

        int fabId = resources.getIdentifier(FAB_ID_NAME, "id", packageName);
        int recyclerViewId = resources.getIdentifier(RECYCLER_VIEW_ID_NAME, "id", packageName);
        int selectMenuId = resources.getIdentifier(SELECT_MENU_ID_NAME, "id", packageName);
        if (fabId == 0 || recyclerViewId == 0) {
            return;
        }

        View fab = root.findViewById(fabId);
        View recyclerView = root.findViewById(recyclerViewId);
        if (fab == null || !(recyclerView instanceof RecyclerView)) {
            return;
        }
        final RecyclerView queueList = (RecyclerView) recyclerView;

        fab.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                RecyclerView.Adapter<?> adapter = queueList.getAdapter();
                int itemCount = adapter == null ? 0 : adapter.getItemCount();
                if (itemCount > 0) {
                    queueList.smoothScrollToPosition(itemCount - 1);
                }
            }
        });

        if (selectMenuId != 0) {
            final View selectMenu = root.findViewById(selectMenuId);
            if (selectMenu != null) {
                updateFabVisibility(fab, selectMenu);
                selectMenu.addOnLayoutChangeListener(new View.OnLayoutChangeListener() {
                    @Override
                    public void onLayoutChange(View v, int left, int top, int right, int bottom,
                                               int oldLeft, int oldTop, int oldRight, int oldBottom) {
                        updateFabVisibility(fab, selectMenu);
                    }
                });
            }
        }
    }

    private static void updateFabVisibility(View fab, View selectMenu) {
        fab.setVisibility(selectMenu.getVisibility() == View.VISIBLE ? View.GONE : View.VISIBLE);
    }
}
